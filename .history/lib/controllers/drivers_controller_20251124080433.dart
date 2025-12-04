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

  // جلب السائقين
  Future<void> fetchDrivers() async {
    try {
      loading(true);
      final res = await _api.get(Env.driversList);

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

      await fetchDrivers();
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

  // جلب الطلبات المكلّفة (اختياري: حسب سائق معيّن)
  Future<void> fetchAssignedOrders({int? driverId}) async {
    assignedLoading(true);
    try {
      final params = driverId == null
          ? null
          : <String, String>{'driver_id': '$driverId'};
      final res = await _api.get(Env.assignedOrders, query: params);

      final listRaw = (res is Map && res['orders'] is List)
          ? (res['orders'] as List)
          : (res is List ? res : const <dynamic>[]);

      final list = listRaw
          .map((e) => OrderModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      assignedOrders.assignAll(list);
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

      await fetchAssignedOrders(); // حدّث القائمة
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

  // إلغاء التكليف (اختياري إذا عندك endpoint)
  // Future<bool> unassignOrder(int orderId) async {
  //   try {
  //     final res = await _api.postForm(Env.unassignDriver, {
  //       'order_id': '$orderId',
  //     });
  //     final ok = (res is Map && (res['status'] == 'success' || res['ok'] == true));
  //     if (!ok) {
  //       final msg =
  //           (res is Map ? (res['message'] ?? res['error']) : res)?.toString() ??
  //               'تعذر إلغاء التكليف';
  //       Get.snackbar('خطأ', msg, snackPosition: SnackPosition.BOTTOM);
  //       return false;
  //     }
  //     await fetchAssignedOrders();
  //     return true;
  //   } catch (e) {
  //     Get.snackbar('خطأ', 'تعذر الاتصال: $e',
  //         snackPosition: SnackPosition.BOTTOM);
  //     return false;
  //   }
  // }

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
