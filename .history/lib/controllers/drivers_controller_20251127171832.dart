// lib/controllers/drivers_controller.dart

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/services/api_service.dart';
import '../core/config/env.dart';
import '../data/models/driver_model.dart';
import '../data/models/order_model.dart';

class DriversController extends GetxController {
  final _api = ApiService();


  bool initializedAssigned = false;

  /* ======================================================
                    السائقين
  ====================================================== */

  final loading = false.obs;
  final saving = false.obs;

  final drivers = <DriverModel>[].obs;
  final filtered = <DriverModel>[].obs;

  final searchCtrl = TextEditingController();
  final nameCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();
  final passCtrl = TextEditingController();

  /* ======================================================
                    كاش داخل الذاكرة (RAM)
  ====================================================== */

  static List<DriverModel>? _driversCache;
  static DateTime? _driversCacheAt;
  static const Duration _driversCacheTTL = Duration(seconds: 30);

  static final Map<String, List<OrderModel>> _assignedCache = {};
  static final Map<String, DateTime> _assignedCacheAt = {};
  static const Duration _assignedCacheTTL = Duration(seconds: 30);

  bool _isFresh(DateTime? t, Duration ttl) {
    if (t == null) return false;
    return DateTime.now().difference(t) < ttl;
  }

  String _assignedKey(int? id) => id?.toString() ?? "all";

  /* ======================================================
                    كاش على الجهاز (SharedPreferences)
  ====================================================== */

  // → حفظ قائمة السائقين
  Future<void> _saveDriversToLocal(List<DriverModel> list) async {
    final prefs = await SharedPreferences.getInstance();
    final jsonList = list.map((e) => jsonEncode(e.toJson())).toList();
    await prefs.setStringList("drivers_cache", jsonList);
    await prefs.setString(
        "drivers_cache_at", DateTime.now().toIso8601String());
  }

  // → تحميل السائقين من الجهاز
  Future<bool> loadDriversFromLocal() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList("drivers_cache");
    final at = prefs.getString("drivers_cache_at");

    if (saved == null || at == null) return false;

    final savedAt = DateTime.tryParse(at);
    if (!_isFresh(savedAt, _driversCacheTTL)) return false;

    final list = saved
        .map((e) => DriverModel.fromJson(jsonDecode(e)))
        .toList();

    drivers.assignAll(list);
    filtered.assignAll(list);
    _driversCache = list;
    _driversCacheAt = savedAt;

    return true;
  }

  /* ======================================================
                    كاش الطلبات المكلّفة
  ====================================================== */

  Future<void> _saveAssignedToLocal(
      String key, List<OrderModel> list) async {
    final prefs = await SharedPreferences.getInstance();
    final stored = list.map((e) => jsonEncode(e.toJson())).toList();
    await prefs.setStringList("assigned_$key", stored);
    await prefs.setString("assigned_${key}_at",
        DateTime.now().toIso8601String());
  }

  Future<List<OrderModel>?> _loadAssignedFromLocal(String key) async {
    final prefs = await SharedPreferences.getInstance();

    final saved = prefs.getStringList("assigned_$key");
    final at = prefs.getString("assigned_${key}_at");

    if (saved == null || at == null) return null;

    final savedAt = DateTime.tryParse(at);
    if (!_isFresh(savedAt, _assignedCacheTTL)) return null;

    return saved
        .map((e) => OrderModel.fromJson(jsonDecode(e)))
        .toList();
  }

  /* ======================================================
                    جلب السائقين
  ====================================================== */

  Future<void> fetchDrivers({bool force = false}) async {
    // العمل بالكاش المحلي أولاً
    if (!force &&
        await loadDriversFromLocal()) {
      return;
    }

    // العمل بكاش الذاكرة
    if (!force &&
        _isFresh(_driversCacheAt, _driversCacheTTL) &&
        _driversCache != null) {
      drivers.assignAll(_driversCache!);
      filtered.assignAll(_driversCache!);
      return;
    }

    try {
      loading(true);

      final res = await _api.get(
        Env.driversList,
        query: {'t': DateTime.now().millisecondsSinceEpoch.toString()},
      );

      final raw = (res is Map && res['data'] is List)
          ? res['data']
          : (res is Map && res['drivers'] is List)
              ? res['drivers']
              : (res is List ? res : <dynamic>[]);

      final list = raw
          .map((e) => DriverModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      drivers.assignAll(list);
      filtered.assignAll(list);

      _driversCache = list;
      _driversCacheAt = DateTime.now();

      // حفظ في الجهاز
      _saveDriversToLocal(list);

    } catch (e) {
      Get.snackbar("خطأ", "تعذر تحميل السائقين: $e",
          snackPosition: SnackPosition.BOTTOM);
    } finally {
      loading(false);
    }
  }

  /* ======================================================
                    البحث
  ====================================================== */

  void onSearchChanged(String q) {
    q = q.trim();
    if (q.isEmpty) {
      filtered.assignAll(drivers);
      return;
    }

    filtered.assignAll(
      drivers.where(
        (d) =>
            d.name.contains(q) ||
            d.phone.contains(q) ||
            d.id.toString() == q,
      ),
    );
  }

  /* ======================================================
                    إضافة سائق
  ====================================================== */

  void resetForm() {
    nameCtrl.clear();
    phoneCtrl.clear();
    passCtrl.clear();
  }

  Future<bool> addDriver() async {
    final name = nameCtrl.text.trim();
    final phone = phoneCtrl.text.trim();
    final pass = passCtrl.text.trim();

    if (name.isEmpty || phone.isEmpty || pass.isEmpty) {
      Get.snackbar("تنبيه", "املأ الاسم/الهاتف/الرقم السري",
          snackPosition: SnackPosition.BOTTOM);
      return false;
    }

    try {
      saving(true);

      final res = await _api.postForm(Env.addDriver, {
        "name": name,
        "phone": phone,
        "password": pass,
      });

      final ok =
          (res is Map && (res['ok'] == true || res['status'] == 'success'));
      if (!ok) {
        Get.snackbar("خطأ", res["message"]?.toString() ?? "فشل الإضافة",
            snackPosition: SnackPosition.BOTTOM);
        return false;
      }

      await fetchDrivers(force: true);
      resetForm();
      return true;

    } catch (e) {
      Get.snackbar("خطأ", "تعذر الاتصال: $e",
          snackPosition: SnackPosition.BOTTOM);
      return false;
    } finally {
      saving(false);
    }
  }

  /* ======================================================
                    حذف سائق
  ====================================================== */

  Future<bool> deleteDriver(DriverModel d) async {
    try {
      final res = await _api.postForm(Env.deleteDriver, {"id": "${d.id}"});

      final ok =
          (res is Map && (res['ok'] == true || res['status'] == "success"));

      if (ok) {
        drivers.removeWhere((e) => e.id == d.id);
        filtered.removeWhere((e) => e.id == d.id);

        _driversCache = drivers.toList();
        _driversCacheAt = DateTime.now();

        // تحديث ذاكرة الجهاز
        _saveDriversToLocal(drivers);

        return true;
      }

      Get.snackbar("خطأ",
          res["message"]?.toString() ?? "تعذر الحذف",
          snackPosition: SnackPosition.BOTTOM);
      return false;

    } catch (e) {
      Get.snackbar("خطأ", "تعذر الاتصال: $e",
          snackPosition: SnackPosition.BOTTOM);
      return false;
    }
  }

  /* ======================================================
                    الطلبات المكلّفة (Assigned)
  ====================================================== */

  final assignedLoading = false.obs;
  final assignedOrders = <OrderModel>[].obs;

    /// واجهة بسيطة لتحميل الطلبات المكلّفة من الكاش (إن وجدت)
  Future<void> loadAssignedFromCache() async {
    final key = _assignedKey(null); // all
    final local = await _loadAssignedFromLocal(key);
    if (local != null) {
      assignedOrders.assignAll(local);
    }
  }


  Future<void> fetchAssignedOrders({int? driverId, bool force = false}) async {
    final key = _assignedKey(driverId);

    // جرب تحميل الكاش من الجهاز
    if (!force) {
      final local = await _loadAssignedFromLocal(key);
      if (local != null) {
        assignedOrders.assignAll(local);
        return;
      }
    }

    // كاش الذاكرة
    if (!force &&
        _assignedCache.containsKey(key) &&
        _isFresh(_assignedCacheAt[key], _assignedCacheTTL)) {
      assignedOrders.assignAll(_assignedCache[key]!);
      return;
    }

    assignedLoading(true);
    try {
      final query = driverId == null
          ? {'t': DateTime.now().millisecondsSinceEpoch.toString()}
          : {
              "driver_id": "$driverId",
              't': DateTime.now().millisecondsSinceEpoch.toString()
            };

      final res = await _api.get(Env.assignedOrders, query: query);

      final raw = (res is Map && res['orders'] is List)
          ? res['orders']
          : (res is List ? res : <dynamic>[]);

      final list = raw
          .map((e) => OrderModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      assignedOrders.assignAll(list);

      _assignedCache[key] = list;
      _assignedCacheAt[key] = DateTime.now();

      // حفظ محلي
      _saveAssignedToLocal(key, list);

    } catch (e) {
      assignedOrders.clear();
      Get.snackbar("خطأ", "تعذر تحميل الطلبات: $e",
          snackPosition: SnackPosition.BOTTOM);
    } finally {
      assignedLoading(false);
    }
  }

  /* ======================================================
                    تكليف طلب لسائق
  ====================================================== */

  Future<bool> assignOrderToDriver({
    required int orderId,
    required int driverId,
  }) async {
    try {
      final res = await _api.postForm(Env.assignDriver, {
        "order_id": "$orderId",
        "driver_id": "$driverId",
      });

      final ok =
          (res is Map && (res['ok'] == true || res['status'] == 'success'));

      if (ok) {
        await fetchAssignedOrders(force: true);
        return true;
      }

      Get.snackbar("خطأ", res["message"]?.toString() ?? "تعذر التكليف",
          snackPosition: SnackPosition.BOTTOM);

      return false;

    } catch (e) {
      Get.snackbar("خطأ", "تعذر الاتصال: $e",
          snackPosition: SnackPosition.BOTTOM);
      return false;
    }
  }

  /* ======================================================
                    دورة الحياة
  ====================================================== */

  @override
  void onInit() {
    super.onInit();
    fetchDrivers();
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
