import 'dart:async';
import 'package:get/get.dart';

import '../core/services/api_service.dart';
import '../core/config/env.dart';
import '../data/models/order_model.dart';

class DriverDetailsController extends GetxController {
  DriverDetailsController(this.driverId, {this.initialName, this.initialPhone});

  final int driverId;
  final String? initialName;
  final String? initialPhone;

  final _api = ApiService();

  // بيانات السائق
  final name = ''.obs;
  final phone = ''.obs;
  final createdAt = ''.obs;

  // الطلبات المكلّفة
  final loading = false.obs;
  final orders = <OrderModel>[].obs;

  int get ordersCount => orders.length;

  /* ===================== كـــاش ===================== */

  // كاش لبيانات السائق: driver_id -> Map<String,dynamic>
  static final Map<int, Map<String, dynamic>> _driverCache = {};
  static final Map<int, DateTime> _driverCacheAt = {};

  // كاش للطلبات المكلّفة: driver_id -> List<OrderModel>
  static final Map<int, List<OrderModel>> _assignedCache = {};
  static final Map<int, DateTime> _assignedCacheAt = {};

  // مدة صلاحية الكاش
  static const Duration _cacheTTL = Duration(seconds: 30);

  bool _isFresh(DateTime? t) {
    if (t == null) return false;
    return DateTime.now().difference(t) < _cacheTTL;
  }

  @override
  void onInit() {
    super.onInit();
    name.value = initialName ?? '';
    phone.value = initialPhone ?? '';
    loadAll();
  }

  Future<void> loadAll() async {
    await Future.wait([
      fetchDriver(),        // يستخدم الكاش داخلياً
      fetchAssignedOrders() // يستخدم الكاش داخلياً
    ]);
  }

  /// جلب بيانات السائق + كاش
  Future<void> fetchDriver({bool force = false}) async {
    // 1) حاول تستخدم الكاش إن كان حديثًا
    if (!force &&
        _driverCache.containsKey(driverId) &&
        _isFresh(_driverCacheAt[driverId])) {
      final data = _driverCache[driverId]!;
      name.value = (data['name'] ?? '').toString();
      phone.value = (data['phone'] ?? '').toString();
      createdAt.value = (data['created_at'] ?? '').toString();
      return;
    }

    // 2) لو مافيش كاش أو قديم → جيب من السيرفر وحدث الكاش
    try {
      final res = await _api.get(
        Env.driverById,
        query: {
          'driver_id': '$driverId',
          // t لكسر كاش البروكسي فقط، الكاش "الحقيقي" عندنا
          't': DateTime.now().millisecondsSinceEpoch.toString(),
        },
      );

      // يدعم {status:data:{...}} أو {driver:{...}}
      final data = res is Map && res['data'] is Map
          ? res['data'] as Map
          : (res is Map && res['driver'] is Map)
              ? res['driver'] as Map
              : null;

      if (data != null) {
        final map = Map<String, dynamic>.from(data);

        // تحديث القيم المعروضة
        name.value = (map['name'] ?? '').toString();
        phone.value = (map['phone'] ?? '').toString();
        createdAt.value = (map['created_at'] ?? '').toString();

        // تخزين في الكاش
        _driverCache[driverId] = map;
        _driverCacheAt[driverId] = DateTime.now();
      }
    } catch (_) {
      // تجاهل الخطأ بهدوء كما في كودك الأصلي
    }
  }

  /// جلب الطلبات المكلّفة للسائق + كاش
  Future<void> fetchAssignedOrders({bool force = false}) async {
    // 1) الكاش
    if (!force &&
        _assignedCache.containsKey(driverId) &&
        _isFresh(_assignedCacheAt[driverId])) {
      orders.assignAll(_assignedCache[driverId]!);
      return;
    }

    // 2) الشبكة + تحديث الكاش
    loading(true);
    try {
      final res = await _api.get(
        Env.assignedOrders,
        query: {
          'driver_id': '$driverId',
          't': DateTime.now().millisecondsSinceEpoch.toString(),
        },
      );

      final listRaw = (res is Map && res['orders'] is List)
          ? (res['orders'] as List)
          : (res is List ? res : const <dynamic>[]);

      final list = listRaw
          .map((e) => OrderModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      orders.assignAll(list);

      // تخزين في الكاش
      _assignedCache[driverId] = list;
      _assignedCacheAt[driverId] = DateTime.now();
    } finally {
      loading(false);
    }
  }
}
