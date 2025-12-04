import 'dart:convert';
import 'package:get/get.dart';
import '../core/services/api_service.dart';
import '../core/config/env.dart';
import '../data/models/offer_model.dart';

class OffersController extends GetxController {
  final _api = ApiService();

  // الحالة والبيانات
  final offers = <OfferModel>[].obs;
  final loading = false.obs;

  // ========= كاش بسيط للعروض (مشترك بين كل النسخ) =========
  static List<OfferModel>? _cacheOffers;
  static DateTime? _cacheAt;
  static const Duration _cacheTtl = Duration(
      seconds: 20); // تقدر تغيّرها (10 / 30 / 60) حسب ما تحب للتطبيق الأدمن

  bool get _hasValidCache {
    if (_cacheOffers == null || _cacheAt == null) return false;
    final diff = DateTime.now().difference(_cacheAt!);
    return diff < _cacheTtl;
  }

  void _updateCacheFromCurrent() {
    _cacheOffers = offers.toList();
    _cacheAt = DateTime.now();
  }

  void _updateCacheFromList(List<OfferModel> list) {
    _cacheOffers = List<OfferModel>.from(list);
    _cacheAt = DateTime.now();
  }

  @override
  void onInit() {
    super.onInit();
    fetchOffers(); // أول تحميل
  }

  /* =================== Utils =================== */
  Map<String, dynamic>? _safeDecode(dynamic res) {
    try {
      if (res == null) return null;
      if (res is Map<String, dynamic>) return res;
      // التقط body إن كان Response
      try {
        final b = (res as dynamic).body;
        if (b is String) res = b;
      } catch (_) {}
      String s = res.toString().trim();
      if (s.isNotEmpty && s.codeUnitAt(0) == 0xFEFF) {
        s = s.substring(1);
      }
      final i = s.indexOf('{'), j = s.lastIndexOf('}');
      if (i != -1 && j != -1 && j > i) {
        s = s.substring(i, j + 1);
      }
      dynamic obj = jsonDecode(s);
      if (obj is String) obj = jsonDecode(obj);
      if (obj is Map<String, dynamic>) return obj;
    } catch (_) {}
    return null;
  }

  bool _looksSuccess(dynamic raw) {
    final s = raw?.toString() ?? '';
    return s.contains('"status":"success"') ||
        s.contains('"ok":true') ||
        s.contains('"code":200');
  }

  /* =================== جلب العروض =================== */
  Future<void> fetchOffers({bool force = false}) async {
    try {
      // ✅ لو عندنا كاش صالح وما طلبنا force، نرجّع منه مباشرة
      if (!force && _hasValidCache) {
        offers.assignAll(_cacheOffers!);
        return;
      }

      loading(true);

      final data = await _api.get(
        Env.offersList,
        query: {
          // كسر كاش السيرفر/الوسيط
          't': DateTime.now().millisecondsSinceEpoch.toString(),
        },
      );

      List<OfferModel> list;
      if (data is List) {
        list = data
            .map((e) => OfferModel.fromJson(e as Map<String, dynamic>))
            .toList();
      } else if (data is Map && data['data'] is List) {
        list = (data['data'] as List)
            .map(
              (e) => OfferModel.fromJson(e as Map<String, dynamic>),
            )
            .toList();
      } else {
        list = <OfferModel>[];
      }

      offers.assignAll(list);

      // ✅ حدّث الكاش
      _updateCacheFromList(list);
    } catch (e) {
      offers.clear();
      Get.snackbar(
        'خطأ',
        'تعذر جلب العروض',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      loading(false);
    }
  }

  /// لو حابب تستخدمها من Pull-to-Refresh مثلاً
  Future<void> refreshOffers() => fetchOffers(force: true);

  /* =================== إضافة/تعديل/حذف =================== */
  /// إضافة عرض. لو [imagePath] موجود تُرسل Multipart (حقل `image`)،
  /// وإلا لو [imageUrl] موجود تُرسل كـ form.
  Future<void> addOffer({
    required String title,
    double? price,
    String? imagePath,
    String? imageUrl,
    String? description,
  }) async {
    try {
      dynamic res;
      if ((imagePath ?? '').isNotEmpty) {
        // multipart: image + form fields
        res = await _api.postMultipart(
          Env.offerAdd,
          fields: {
            'title': title,
            if (price != null) 'price': '$price',
            if ((description ?? '').isNotEmpty) 'description': description!,
          },
          filePath: imagePath!,
          fieldName: 'image',
        );
      } else {
        // form only (قد يحتوي image_url كرابط)
        res = await _api.postForm(Env.offerAdd, {
          'title': title,
          if (price != null) 'price': '$price',
          if ((imageUrl ?? '').isNotEmpty) 'image_url': imageUrl!,
          if ((description ?? '').isNotEmpty) 'description': description!,
        });
      }

      final j = _safeDecode(res);
      if (j != null && ((j['ok'] == true) || (j['status'] == 'success'))) {
        await fetchOffers(force: true); // ✅ حدّث من السيرفر + الكاش
        Get.back(); // إغلاق الشيت/الصفحة إن وُجدت
        return;
      }
      if (j == null && _looksSuccess(res)) {
        await fetchOffers(force: true);
        Get.back();
        return;
      }
      final msg = j?['message']?.toString() ?? 'تعذر إضافة العرض';
      Get.snackbar('خطأ', msg, snackPosition: SnackPosition.BOTTOM);
    } catch (e) {
      Get.snackbar(
        'خطأ',
        'تعذر إضافة العرض',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<void> updateOffer(OfferModel m, {String? imagePath}) async {
    try {
      dynamic res;
      if ((imagePath ?? '').isNotEmpty) {
        res = await _api.postMultipart(
          Env.offerUpdate,
          fields: {
            'id': '${m.id}',
            'title': m.title,
            if (m.price != null) 'price': '${m.price}',
          },
          filePath: imagePath!,
          fieldName: 'image',
        );
      } else {
        res = await _api.postForm(Env.offerUpdate, {
          'id': '${m.id}',
          'title': m.title,
          'image_url': m.imageUrl,
          if (m.price != null) 'price': '${m.price}',
        });
      }

      final j = _safeDecode(res);
      if ((j != null && ((j['ok'] == true) || (j['status'] == 'success'))) ||
          (j == null && _looksSuccess(res))) {
        await fetchOffers(force: true); // ✅ تحديث من السيرفر + كاش
        Get.back();
      } else {
        final msg = j?['message']?.toString() ?? 'تعذر تعديل العرض';
        Get.snackbar('خطأ', msg, snackPosition: SnackPosition.BOTTOM);
      }
    } catch (e) {
      Get.snackbar(
        'خطأ',
        'تعذر تعديل العرض',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<void> deleteOffer(int id) async {
    try {
      final res = await _api.postForm(Env.offerDelete, {'id': '$id'});
      final j = _safeDecode(res);
      final ok =
          (j != null && ((j['ok'] == true) || (j['status'] == 'success'))) ||
          _looksSuccess(res);
      if (ok) {
        offers.removeWhere((o) => o.id == id);

        // ✅ حدّث الكاش أيضاً لو موجود
        if (_cacheOffers != null) {
          _cacheOffers =
              _cacheOffers!.where((o) => o.id != id).toList(growable: false);
          _cacheAt = DateTime.now();
        }
      } else {
        final msg = j?['message']?.toString() ?? 'تعذر حذف العرض';
        Get.snackbar('خطأ', msg, snackPosition: SnackPosition.BOTTOM);
      }
    } catch (e) {
      Get.snackbar(
        'خطأ',
        'تعذر حذف العرض',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }
}
