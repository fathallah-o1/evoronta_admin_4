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

  @override
  void onInit() {
    super.onInit();
    name.value = initialName ?? '';
    phone.value = initialPhone ?? '';
    loadAll();
  }

  Future<void> loadAll() async {
    await Future.wait([fetchDriver(), fetchAssignedOrders()]);
  }

  Future<void> fetchDriver() async {
    try {
      final res = await _api.get(
        Env.driverById,
        query: {'driver_id': '$driverId'},
      );
      // يدعم {status:data:{...}} أو {driver:{...}}
      final data = res is Map && res['data'] is Map
          ? res['data'] as Map
          : (res is Map && res['driver'] is Map)
          ? res['driver'] as Map
          : null;

      if (data != null) {
        name.value = (data['name'] ?? '').toString();
        phone.value = (data['phone'] ?? '').toString();
        createdAt.value = (data['created_at'] ?? '').toString();
      }
    } catch (_) {}
  }

  Future<void> fetchAssignedOrders() async {
    loading(true);
    try {
      final res = await _api.get(
        Env.assignedOrders,
        query: {'driver_id': '$driverId'},
      );
      final listRaw = (res is Map && res['orders'] is List)
          ? (res['orders'] as List)
          : (res is List ? res : const <dynamic>[]);

      final list = listRaw
          .map((e) => OrderModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      orders.assignAll(list);
    } finally {
      loading(false);
    }
  }
}
