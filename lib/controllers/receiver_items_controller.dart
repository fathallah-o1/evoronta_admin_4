import 'dart:convert';
import 'package:get/get.dart';
import '../core/services/api_service.dart';
import '../core/config/env.dart';
import '../data/models/item_model.dart';

class ReceiverItemsController extends GetxController {
  final _api = ApiService();

  final loading = false.obs;
  final items = <ItemModel>[].obs;

  /* ===========================
      🟢 كــاش الأصــنــاف
     =========================== */

  static List<ItemModel>? _cacheItems;       // قائمة الكاش
  static DateTime? _cacheAt;                 // وقت التحديث
  static const Duration _ttl = Duration(seconds: 30); // مدة الصلاحية

  bool _isFresh(DateTime? t) {
    if (t == null) return false;
    return DateTime.now().difference(t) < _ttl;
  }

  @override
  void onInit() {
    super.onInit();
    fetchItems();
  }

  /* ===========================
      🟢 جلب الأصناف + كاش
     =========================== */
  Future<void> fetchItems({bool force = false}) async {
    // 1) لو الكاش حديث → استعمله وارجع
    if (!force && _cacheItems != null && _isFresh(_cacheAt)) {
      items.assignAll(_cacheItems!);
      return;
    }

    loading(true);
    try {
      dynamic res = await _api.get(Env.receiverGetItems);

      // 🔍 لو الرد String نجرب نفكّه JSON
      if (res is String) {
        try {
          res = jsonDecode(res);
        } catch (_) {}
      }

      final list = (res is Map && res['items'] is List)
          ? (res['items'] as List)
          : (res is List ? res : const []);

      final parsed = list
          .map((e) => ItemModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      items.assignAll(parsed);

      // 🟢 خزّن في الكاش
      _cacheItems = parsed;
      _cacheAt = DateTime.now();
    } finally {
      loading(false);
    }
  }

  /* ===========================
      🟢 تشغيل/إيقاف صنف
     =========================== */
  Future<void> toggleItem(ItemModel it, bool value) async {
    try {
      final res = await _api.postForm(Env.receiverToggleItem, {
        'item_id': '${it.id}',
        'is_active': value ? '1' : '0',
      });

      // نتحقق من الرد لو فيه status=error
      dynamic obj = res;
      if (res is String) {
        try {
          obj = jsonDecode(res);
        } catch (_) {}
      }
      if (obj is Map && obj['status'] == 'error') {
        Get.snackbar(
          'خطأ',
          (obj['message'] ?? 'تعذّر تحديث حالة الصنف').toString(),
          snackPosition: SnackPosition.BOTTOM,
        );
        return;
      }

      final i = items.indexWhere((x) => x.id == it.id);
      if (i != -1) {
        items[i] = items[i].copyWith(isActive: value);

        // 🔄 تحدّيث الكاش مباشرة
        _cacheItems = items.toList();
        _cacheAt = DateTime.now();
      }
    } catch (e) {
      Get.snackbar(
        'خطأ',
        'تعذّر تحديث حالة الصنف: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  /* ===========================
      🟢 تعديل الكمية اليومية
     =========================== */
  Future<void> setDailyQuota(ItemModel it, int? quota) async {
    try {
      final res = await _api.postForm(Env.receiverSetQuota, {
        'item_id': '${it.id}',
        // لو null معناها إزالة الحد اليومي (حسب منطق الـ PHP عندك)
        'daily_quota': quota == null ? 'null' : '$quota',
      });

      // نفك الرد ونتأكد من status
      dynamic obj = res;
      if (res is String) {
        try {
          obj = jsonDecode(res);
        } catch (_) {}
      }

      if (obj is Map && obj['status'] != null && obj['status'] != 'success') {
        Get.snackbar(
          'خطأ',
          (obj['message'] ?? 'تعذّر حفظ الحد اليومي').toString(),
          snackPosition: SnackPosition.BOTTOM,
        );
        return;
      }

      // ✅ نحدّث العنصر محلياً (حتى يظهر فوراً)
      final i = items.indexWhere((x) => x.id == it.id);
      if (i != -1) {
        items[i] = items[i].copyWith(
          dailyQuota: quota,
          quotaUsed: 0,
          remaining: quota,
          // لو فيه حد يومي جديد نخلي الصنف فعّال تلقائياً
          isActive: (quota == null) ? items[i].isActive : true,
        );

        // تحديث الكاش من النسخة الجديدة
        _cacheItems = items.toList();
      }

      // ❗ مهم: نلغي صلاحية الكاش ونعيد الجلب من السيرفر
      _cacheAt = null;
      await fetchItems(force: true);

      Get.snackbar(
        'تم',
        quota == null
            ? 'تم إلغاء الحد اليومي للصنف'
            : 'تم تعيين الحد اليومي للصنف إلى $quota',
        snackPosition: SnackPosition.BOTTOM,
      );
    } catch (e) {
      Get.snackbar(
        'خطأ',
        'تعذّر حفظ الحد اليومي: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  /* ===========================
      🟢 إغلاق جميع الأصناف
     =========================== */
  Future<void> closeAllItems() async {
    if (items.isEmpty) {
      Get.snackbar(
        'تنبيه',
        'لا توجد أصناف لإغلاقها',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    if (loading.value) return;

    loading(true);
    try {
      final currentItems = items.toList();

      for (final it in currentItems) {
        if (it.isActive) {
          await toggleItem(it, false);
        }
      }

      Get.snackbar(
        'تم',
        'تم إغلاق جميع الأصناف لليوم',
        snackPosition: SnackPosition.BOTTOM,
      );
    } catch (e) {
      Get.snackbar(
        'خطأ',
        'تعذّر إغلاق جميع الأصناف: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      loading(false);

      // 🟢 تحديث الكاش
      _cacheItems = items.toList();
      _cacheAt = DateTime.now();
    }
  }
}
