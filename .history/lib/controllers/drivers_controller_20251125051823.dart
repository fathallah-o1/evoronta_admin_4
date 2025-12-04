// lib/controllers/drivers_controller.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../core/services/api_service.dart';
import '../core/config/env.dart';
import '../data/models/driver_model.dart';
import '../data/models/order_model.dart';

class DriversController extends GetxController {
  final _api = ApiService();

  /* ===================== سائقون ===================== */

  // حالة التحميل والحفظ
  final loading = false.obs;
  final saving = false.obs;

  // البيانات
  final drivers = <DriverModel>[].obs;
  final filtered = <DriverModel>[].obs;

  // حقول البحث/الإضافة
  final searchCtrl = TextEditingController();
  final nameCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();
  final passCtrl = TextEditingController();

  /* ===================== كـــاش للسائقين ===================== */

  static List<DriverModel>? _driversCache;
  static DateTime? _driversCacheAt;
  static const Duration _driversCacheTTL = Duration(seconds: 30);

  // كاش للطلبات المكلّفة (حسب السائق أو all)
  static final Map<String, List<OrderModel>> _assignedCache = {};
  static final Map<String, DateTime> _assignedCacheAt = {};
  static const Duration _assignedCacheTTL = Duration(seconds: 30);

  bool _isFresh(DateTime? t, Duration ttl) {
    if (t == null) return false;
    return DateTime.now().difference(t) < ttl;
  }

  String _assignedKey(int? driverId) => driverId?.toString() ?? 'all';

  // جلب السائقين
  Future<void> fetchDrivers({bool force = false}) async {
    // 1) لو عندي كاش حديث → رجّعه بدل ريكوست جديد
    if (!force && _isFresh(_driversCacheAt, _driversCacheTTL) && _driversCache != null) {
      drivers.assignAll(_driversCache!);
      filtered.assignAll(_driversCache!);
      return;
    }

    try {
      loading(true);
      final res = await _api.get(
        Env.driversList,
        query: {
          // t لكسر كاش البروكسي فقط
          't': DateTime.now().millisecondsSinceEpoch.toString(),
        },
      );

      // يدعم شكلين للـ API: {status, data} أو {drivers: []} أو List مباشرة
      final listRaw = (res is Map && res['data'] is List)
          ? res['data'] as List
          : (res is Map && res['drivers'] is List)
              ? res['drivers'] as List
              : (res is List ? res : const <dynamic>[]);

      final list = listRaw
          .map((e) => DriverModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      drivers.assignAll(list);
      filtered.assignAll(list);

      // ✅ حفظ في الكاش
      _driversCache = list;
      _driversCacheAt = DateTime.now();
    } catch (e) {
      Get.snackbar(
        'خطأ',
        'تعذر تحميل السائقين: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
      drivers.clear();
      filtered.clear();
    } finally {
      loading(false);
    }
  }

  // تصفية/بحث
  void onSearchChanged(String q) {
    q = q.trim();
    if (q.isEmpty) {
      filtered.assignAll(drivers);
      return;
    }
    filtered.assignAll(
      drivers.where(
        (d) =>
            d.name.contains(q) || d.phone.contains(q) || d.id.toString() == q,
      ),
    );
  }

  // مسح حقول الإضافة
  void resetForm() {
    nameCtrl.clear();
    phoneCtrl.clear();
    passCtrl.clear();
  }

  // إضافة سائق جديد
  Future<bool> addDriver() async {
    final name = nameCtrl.text.trim();
    final phone = phoneCtrl.text.trim();
    final pass = passCtrl.text.trim();

    if (name.isEmpty || phone.isEmpty || pass.isEmpty) {
      Get.snackbar(
        'تنبيه',
        'املأ الاسم/الهاتف/الرقم السري',
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    }

    try {
      saving(true);
      final res = await _api.postForm(Env.addDriver, {
        'name': name,
        'phone': phone,
        'password': pass,
      });

      final ok =
          (res is Map && (res['status'] == 'success' || res['ok'] == true));
      if (!ok) {
        final msg =
            (res is Map ? (res['message'] ?? res['error']) : res)?.toString() ??
                'فشل الإضافة';
        Get.snackbar('خطأ', msg, snackPosition: SnackPosition.BOTTOM);
        return false;
      }

      // بعد الإضافة نعيد تحميل القائمة ونحدّث الكاش تلقائياً
      await fetchDrivers(force: true);
      resetForm();
      return true;
    } catch (e) {
      Get.snackbar(
        'خطأ',
        'تعذر الاتصال: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    } finally {
      saving(false);
    }
  }

  // حذف سائق (يمكنك استدعاؤها من الواجهة بعد تأكيد المستخدم)
  Future<bool> deleteDriver(DriverModel d) async {
    try {
      final res = await _api.postForm(Env.deleteDriver, {
        'id': d.id.toString(),
      });
      final ok =
          (res is Map && (res['status'] == 'success' || res['ok'] == true));
      if (ok) {
        drivers.removeWhere((e) => e.id == d.id);
        filtered.removeWhere((e) => e.id == d.id);

        // حدّث الكاش بعد الحذف
        _driversCache = drivers.toList();
        _driversCacheAt = DateTime.now();

        return true;
      } else {
        final msg =
            (res is Map ? (res['message'] ?? res['error']) : res)?.toString() ??
                'تعذر الحذف';
        Get.snackbar('خطأ', msg, snackPosition: SnackPosition.BOTTOM);
        return false;
      }
    } catch (e) {
      Get.snackbar(
        'خطأ',
        'تعذر الاتصال: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    }
  }

  /* ===================== الطلبات المكلّفة ===================== */

  final assignedLoading = false.obs;
  final assignedOrders = <OrderModel>[].obs;

  // جلب الطلبات المكلّفة (اختياري: حسب سائق معيّن) + كاش
  Future<void> fetchAssignedOrders({int? driverId, bool force = false}) async {
    final key = _assignedKey(driverId);

    // 1) استخدم الكاش لو حديث
    if (!force &&
        _assignedCache.containsKey(key) &&
        _isFresh(_assignedCacheAt[key], _assignedCacheTTL)) {
      assignedOrders.assignAll(_assignedCache[key]!);
      return;
    }

    assignedLoading(true);
    try {
      final params = driverId == null
          ? {
              't': DateTime.now().millisecondsSinceEpoch.toString(),
            }
          : <String, String>{
              'driver_id': '$driverId',
              't': DateTime.now().millisecondsSinceEpoch.toString(),
            };

      final res = await _api.get(Env.assignedOrders, query: params);

      final listRaw = (res is Map && res['orders'] is List)
          ? (res['orders'] as List)
          : (res is List ? res : const <dynamic>[]);

      final list = listRaw
          .map((e) => OrderModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      assignedOrders.assignAll(list);

      // ✅ خزّن في الكاش حسب key (سائق معيّن أو all)
      _assignedCache[key] = list;
      _assignedCacheAt[key] = DateTime.now();
    } catch (e) {
      Get.snackbar(
        'خطأ',
        'تعذر تحميل الطلبات المكلّفة: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
      assignedOrders.clear();
    } finally {
      assignedLoading(false);
    }
  }

  // تكليف طلب لسائق
  Future<bool> assignOrderToDriver({
    required int orderId,
    required int driverId,
  }) async {
    try {
      final res = await _api.postForm(Env.assignDriver, {
        'order_id': '$orderId',
        'driver_id': '$driverId',
      });

      final ok =
          (res is Map && (res['status'] == 'success' || res['ok'] == true));
      if (!ok) {
        final msg =
            (res is Map ? (res['message'] ?? res['error']) : res)?.toString() ??
                'تعذر التكليف';
        Get.snackbar('خطأ', msg, snackPosition: SnackPosition.BOTTOM);
        return false;
      }

      // بعد التكليف نحدّث قائمة الطلبات المكلّفة عالميًا
      await fetchAssignedOrders(force: true);
      // ولو حابب تحدّث لسائق معين بس، تقدر تنادي:
      // await fetchAssignedOrders(driverId: driverId, force: true);

      return true;
    } catch (e) {
      Get.snackbar(
        'خطأ',
        'تعذر الاتصال: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    }
  }

  /* ===================== دورة الحياة ===================== */

  @override
  void onInit() {
    super.onInit();
    fetchDrivers();
    // ممكن تفعل البحث التلقائي بدِلاي:
    // debounce(searchCtrl.text.obs, (_) => onSearchChanged(searchCtrl.text));
  }

  @override
  void onClose() {
    searchCtrl.dispose();
    nameCtrl.dispose();
    phoneCtrl.dispose();
    passCtrl.dispose();
    super.onClose();
  }
}
