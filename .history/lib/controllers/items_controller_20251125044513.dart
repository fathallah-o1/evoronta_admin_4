import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http; // <-- جديد
import '../core/config/env.dart';
import '../core/services/api_service.dart';
import '../data/models/category_model.dart';
import '../data/models/item_model.dart';

class ItemsController extends GetxController {
  final _api = ApiService();

  // =================== 🔹 Cache ثابت للأصناف والأقسام 🔹 ===================
  static List<ItemModel>? _cacheItems;
  static DateTime? _cacheItemsTime;
  static const Duration _itemsCacheDuration = Duration(seconds: 60);

  static List<CategoryModel>? _cacheCategories;
  static DateTime? _cacheCategoriesTime;
  static const Duration _catsCacheDuration = Duration(minutes: 5);
  // =================== =================== ===================

  /* =================== حالات عامة =================== */
  final loading = false.obs; // لجلب القائمة
  final saving = false.obs; // للحفظ/التعديل

  /* =================== بيانات الأصناف =================== */
  final items = <ItemModel>[].obs; // المصدر
  final filtered = <ItemModel>[].obs; // ناتج البحث

  /* =================== بحث =================== */
  final searchCtrl = TextEditingController();

  /* =================== نموذج إضافة/تعديل =================== */
  final nameCtrl = TextEditingController();
  final descCtrl = TextEditingController();
  final priceCtrl = TextEditingController();
  final discountCtrl = TextEditingController();

  /* =================== الأقسام =================== */
  final categories = <CategoryModel>[].obs;
  final selectedCategoryId = Rxn<int>();

  /* =================== الصور =================== */
  final _picker = ImagePicker();
  File? imageFile; // ملف محلي عند الاختيار
  final imagePath = ''.obs; // معاينة محلية
  final currentImageUrl = ''.obs; // رابط الشبكة الحالي عند التعديل

  /* =================== Utils لمرونة رد الـ API =================== */
  bool _isSuccess(dynamic res) {
    try {
      if (res is Map) return res['ok'] == true || res['status'] == 'success';
      if (res is String) {
        final m = jsonDecode(res);
        return m is Map &&
            (m['ok'] == true || m['status'] == 'success');
      }
    } catch (_) {/* ignore */}
    return false;
  }

  Map<String, dynamic>? _dataMap(dynamic res) {
    try {
      final m = (res is String) ? jsonDecode(res) : res;
      if (m is Map) {
        if (m['data'] is Map) {
          return (m['data'] as Map).cast<String, dynamic>();
        }
        // أحياناً الباك يرجّع العنصر مباشرة
        if (m['item'] is Map) {
          return (m['item'] as Map).cast<String, dynamic>();
        }
      }
    } catch (_) {/* ignore */}
    return null;
  }

  String _err(dynamic res, String fallback) {
    try {
      final m = (res is String) ? jsonDecode(res) : res;
      if (m is Map && m['message'] != null) {
        return m['message'].toString();
      }
    } catch (_) {/* ignore */}
    return fallback;
  }

  /* =================== Lifecycle =================== */
  @override
  void onInit() {
    super.onInit();
    fetchItems();
    fetchCategories();

    // أي تغيير في items يعيد تطبيق الفلترة الحالية
    ever<List<ItemModel>>(items, (_) => _applyFilter());
    searchCtrl.addListener(_applyFilter);
  }

  @override
  void onClose() {
    searchCtrl.dispose();
    nameCtrl.dispose();
    descCtrl.dispose();
    priceCtrl.dispose();
    discountCtrl.dispose();
    super.onClose();
  }

  /* =================== جلب الأقسام =================== */
  Future<void> fetchCategories() async {
    // 🔹 جرّب الكاش أولاً
    try {
      final now = DateTime.now();
      if (categories.isEmpty &&
          _cacheCategories != null &&
          _cacheCategoriesTime != null &&
          now.difference(_cacheCategoriesTime!) <=
              _catsCacheDuration) {
        categories.assignAll(_cacheCategories!);
        return;
      }
    } catch (_) {}

    try {
      final res = await _api.get(Env.categoriesList);
      List raw;
      if (res is Map && res['data'] is List) {
        raw = res['data'] as List;
      } else if (res is List) {
        raw = res;
      } else if (res is String) {
        final j = jsonDecode(res);
        raw = (j is Map && j['data'] is List)
            ? j['data']
            : (j is List ? j : []);
      } else {
        raw = const [];
      }

      final list = raw
          .map(
            (e) => CategoryModel.fromJson(
                Map<String, dynamic>.from(e as Map)),
          )
          .toList();

      categories.assignAll(list);

      // 🔹 حدّث كاش الأقسام
      _cacheCategories = List<CategoryModel>.from(list);
      _cacheCategoriesTime = DateTime.now();
    } catch (e) {
      categories.clear();
      Get.snackbar(
        'خطأ',
        'تعذر جلب الأقسام: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  /* =================== جلب الأصناف =================== */
  Future<void> fetchItems() async {
    // 🔹 جرّب الكاش أولاً
    try {
      final now = DateTime.now();
      if (items.isEmpty &&
          _cacheItems != null &&
          _cacheItemsTime != null &&
          now.difference(_cacheItemsTime!) <=
              _itemsCacheDuration) {
        items.assignAll(_cacheItems!);
        filtered.assignAll(_cacheItems!);
        return;
      }
    } catch (_) {}

    try {
      loading(true);
      final res = await _api.get(Env.itemsList);
      List raw;

      if (res is List) {
        raw = res;
      } else if (res is Map && res['items'] is List) {
        raw = res['items'] as List;
      } else if (res is String) {
        final j = jsonDecode(res);
        if (j is List) {
          raw = j;
        } else if (j is Map && j['items'] is List) {
          raw = j['items'];
        } else {
          raw = const [];
        }
      } else {
        raw = const [];
      }

      final parsed = raw
          .map((e) =>
              ItemModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();

      items.assignAll(parsed);
      filtered.assignAll(parsed);

      // 🔹 حدّث كاش الأصناف
      _cacheItems = List<ItemModel>.from(parsed);
      _cacheItemsTime = DateTime.now();
    } catch (e) {
      items.clear();
      filtered.clear();
      Get.snackbar(
        'خطأ',
        'تعذر جلب الأصناف: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      loading(false);
    }
  }

  /* =================== فلترة البحث =================== */
  void _applyFilter() {
    final q = searchCtrl.text.trim();
    if (q.isEmpty) {
      filtered.assignAll(items);
      return;
    }
    filtered.assignAll(
      items.where(
        (it) =>
            it.name.toString().contains(q) ||
            it.description.toString().contains(q),
      ),
    );
  }

  void onSearchChanged(String _) => _applyFilter();

  /* =================== اختيار صورة ورفع =================== */
  Future<void> pickImageFromGallery() async {
    final XFile? picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 90,
    );
    if (picked != null) {
      imageFile = File(picked.path);
      imagePath.value = picked.path; // للمعاينة
    }
  }

  Future<bool> updateItem(int id) async {
    if (nameCtrl.text.trim().isEmpty ||
        priceCtrl.text.trim().isEmpty) {
      Get.snackbar('تنبيه', 'أدخل الاسم والسعر',
          snackPosition: SnackPosition.BOTTOM);
      return false;
    }
    try {
      saving(true);
      final fields = <String, String>{
        'id': id.toString(),
        'name': nameCtrl.text.trim(),
        'description': descCtrl.text.trim(),
        'price': priceCtrl.text.trim(),
        'discount': discountCtrl.text.trim(),
        'category_id':
            selectedCategoryId.value?.toString() ?? '',
        // عند عدم اختيار صورة جديدة، نمرّر رابط الحالية ليحتفظ بها السيرفر
        if (imageFile == null &&
            currentImageUrl.value.isNotEmpty)
          'image_url': currentImageUrl.value,
      };

      Map<String, dynamic> resMap;

      if (imageFile != null) {
        // تعديل مع صورة جديدة: Multipart إلى endpoint التحديث
        resMap = await _postMultipart(
          url: Env.itemUpdate, // update_item.php
          fields: fields,
          image: imageFile!,
        );
      } else {
        // لا توجد صورة جديدة
        final res = await _api.postForm(Env.itemUpdate, fields);
        resMap = (res is Map<String, dynamic>)
            ? res
            : (res is String
                ? (jsonDecode(res) as Map<String, dynamic>)
                : <String, dynamic>{});
      }

      if (_okFromMap(resMap)) {
        final data = _dataMap(resMap);
        if (data != null) {
          final updated = ItemModel.fromJson(data);
          final idx =
              items.indexWhere((e) => e.id == updated.id);
          if (idx != -1) {
            items[idx] = updated;
            items.refresh();
          } else {
            await fetchItems();
          }
        } else {
          await fetchItems();
        }

        // 🔹 تحديث الكاش بعد التعديل
        _cacheItems = List<ItemModel>.from(items);
        _cacheItemsTime = DateTime.now();

        resetForm();
        return true;
      } else {
        Get.snackbar('خطأ', _err(resMap, 'فشل التعديل'),
            snackPosition: SnackPosition.BOTTOM);
        return false;
      }
    } catch (e) {
      Get.snackbar('خطأ', 'فشل الاتصال: $e',
          snackPosition: SnackPosition.BOTTOM);
      return false;
    } finally {
      saving(false);
    }
  }

  /* =================== إضافة صنف =================== */
  Future<bool> saveNewItem() async {
    if (nameCtrl.text.trim().isEmpty ||
        priceCtrl.text.trim().isEmpty) {
      Get.snackbar('تنبيه', 'أدخل الاسم والسعر',
          snackPosition: SnackPosition.BOTTOM);
      return false;
    }
    if (selectedCategoryId.value == null) {
      Get.snackbar('تنبيه', 'اختر قسماً',
          snackPosition: SnackPosition.BOTTOM);
      return false;
    }
    try {
      saving(true);

      // الحقول المشتركة
      final fields = <String, String>{
        'name': nameCtrl.text.trim(),
        'description': descCtrl.text.trim(),
        'price': priceCtrl.text.trim(),
        'discount': discountCtrl.text.trim(),
        'category_id': selectedCategoryId.value.toString(),
      };

      Map<String, dynamic> resMap;

      if (imageFile != null) {
        // طلب واحد Multipart إلى add_item.php يتضمن الصورة بالحقل 'image'
        resMap = await _postMultipart(
          url: Env.itemAdd, // add_item.php
          fields: fields,
          image: imageFile!,
        );
      } else {
        // لا توجد صورة: استخدم نفس طريقتك السابقة (x-www-form-urlencoded)
        final res = await _api.postForm(Env.itemAdd, fields);
        resMap = (res is Map<String, dynamic>)
            ? res
            : (res is String
                ? (jsonDecode(res) as Map<String, dynamic>)
                : <String, dynamic>{});
      }

      if (_okFromMap(resMap)) {
        final data = _dataMap(resMap);
        if (data != null) {
          final newItem = ItemModel.fromJson(data);
          items.insert(0, newItem);
        } else {
          await fetchItems();
        }

        // 🔹 تحديث الكاش بعد الإضافة
        _cacheItems = List<ItemModel>.from(items);
        _cacheItemsTime = DateTime.now();

        resetForm();
        return true;
      } else {
        Get.snackbar('خطأ', _err(resMap, 'فشل الحفظ'),
            snackPosition: SnackPosition.BOTTOM);
        return false;
      }
    } catch (e) {
      Get.snackbar('خطأ', 'فشل الاتصال: $e',
          snackPosition: SnackPosition.BOTTOM);
      return false;
    } finally {
      saving(false);
    }
  }

  /* =================== حذف صنف =================== */
  void confirmDelete(ItemModel it) {
    Get.defaultDialog(
      title: 'تأكيد الحذف',
      middleText: 'هل تريد حذف "${it.name}" ؟',
      textConfirm: 'حذف',
      textCancel: 'إلغاء',
      confirmTextColor: Colors.white,
      buttonColor: Colors.red,
      onConfirm: () async {
        Get.back();
        await deleteItem(it);
      },
    );
  }

  Future<void> deleteItem(ItemModel it) async {
    final idx = items.indexWhere((e) => e.id == it.id);
    if (idx == -1) return;
    final removed = items.removeAt(idx); // تفاؤلي

    try {
      final res = await _api.postForm(
          Env.itemDelete, {'id': it.id.toString()});
      if (_isSuccess(res)) {
        Get.snackbar(
          'تم',
          'تم حذف ${it.name}',
          snackPosition: SnackPosition.BOTTOM,
        );

        // 🔹 تحديث الكاش بعد الحذف
        _cacheItems = List<ItemModel>.from(items);
        _cacheItemsTime = DateTime.now();
      } else {
        items.insert(idx, removed);
        Get.snackbar(
          'خطأ',
          _err(res, 'فشل الحذف'),
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (e) {
      items.insert(idx, removed);
      Get.snackbar(
        'خطأ',
        'تعذر الاتصال: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<Map<String, dynamic>> _postMultipart({
    required String url,
    required Map<String, String> fields,
    required File image,
  }) async {
    final uri = Uri.parse(url);
    final req = http.MultipartRequest('POST', uri);

    // الحقول النصيّة
    fields.removeWhere((k, v) => v.isEmpty); // تنظيف
    req.fields.addAll(fields);

    // ملف الصورة بالحقل 'image'
    req.files.add(
      await http.MultipartFile.fromPath('image', image.path),
    );

    final streamed = await req.send();
    final resp = await http.Response.fromStream(streamed);
    final body = resp.body;

    try {
      final m = jsonDecode(body);
      if (m is Map<String, dynamic>) return m;
    } catch (_) {/* ignore */}
    return {'ok': false, 'message': body};
  }

  /// توحيد الحكم على النجاح من ردّ JSON
  bool _okFromMap(Map<String, dynamic> m) =>
      m['ok'] == true || m['status']?.toString() == 'success';

  /* =================== تجهيز نموذج التعديل =================== */
  void prepareEdit(ItemModel it) {
    nameCtrl.text = it.name;
    descCtrl.text = it.description;
    priceCtrl.text = it.price.toString();
    discountCtrl.clear(); // غيّرها لو عندك قيمة
    selectedCategoryId.value = it.categoryId;
    imageFile = null;
    imagePath.value = '';
    currentImageUrl.value = it.imageUrl; // رابط الشبكة الحالي
  }

  /* =================== تنظيف =================== */
  void resetForm() {
    nameCtrl.clear();
    descCtrl.clear();
    priceCtrl.clear();
    discountCtrl.clear();
    selectedCategoryId.value = null;
    imageFile = null;
    imagePath.value = '';
    // لا تمسح currentImageUrl هنا — تُمسح بعد نجاح حفظ/تعديل
  }

  /* =================== معاينة سريعة =================== */
  void viewItem(ItemModel it) {
    Get.snackbar('معاينة', it.name,
        snackPosition: SnackPosition.BOTTOM);
  }
}
