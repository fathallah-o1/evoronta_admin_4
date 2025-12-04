// lib/views/receiver/receiver_assign_page.dart

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../controllers/drivers_controller.dart';
import '../../data/models/order_model.dart';
import 'dart:convert';

class ReceiverAssignPage extends StatelessWidget {
  const ReceiverAssignPage({super.key});

  static const brown = Color(0xFF6F3F17);
  static const bg = Color(0xFFF3F0ED);

  @override
  Widget build(BuildContext context) {
    final driversC = Get.isRegistered<DriversController>()
        ? Get.find<DriversController>()
        : Get.put(DriversController());

    // تحميل أول مرّة (مع كاش)
    if (!driversC.initializedAssigned) {
      driversC.initializedAssigned = true;
      driversC.loadAssignedFromCache();
      driversC.fetchAssignedOrders();
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: bg,
        body: Obx(() {
          final list = driversC.assignedOrders;

          if (driversC.assignedLoading.value && list.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          if (list.isEmpty) {
            return RefreshIndicator(
              onRefresh: driversC.fetchAssignedOrders,
              child: ListView(
                padding: const EdgeInsets.only(top: 140),
                children: const [
                  Icon(Icons.receipt_long, size: 60, color: Colors.grey),
                  SizedBox(height: 15),
                  Center(
                    child: Text(
                      'لا توجد طلبات مكلفة حالياً',
                      style: TextStyle(fontSize: 16),
                    ),
                  )
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: driversC.fetchAssignedOrders,
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
              itemCount: list.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) => _AssignedOrderCard(order: list[i]),
            ),
          );
        }),
      ),
    );
  }
}

/* ============================================================
                      بطاقة الطلب (Card)
   ============================================================ */

class _AssignedOrderCard extends StatelessWidget {
  const _AssignedOrderCard({required this.order});
  final OrderModel order;

  static const brown = Color(0xFF6F3F17);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ----------------  رقم الطلب + الحالة ----------------
          Row(
            children: [
              Text(
                "#${order.id}",
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: brown,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  order.status == "assigned"
                      ? "مكلف"
                      : order.status == "pending"
                          ? "معلق"
                          : order.status,
                  style: const TextStyle(
                    color: Colors.orange,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          // ---------------- السائق ----------------
          Row(
            children: [
              const Icon(Icons.person_outline, size: 18, color: Colors.grey),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  order.driverName?.isNotEmpty == true
                      ? "السائق: ${order.driverName}"
                      : "—",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          // ---------------- العنوان ----------------
          Row(
            children: [
              const Icon(Icons.location_on_outlined,
                  size: 18, color: Colors.grey),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  order.address.isEmpty ? "—" : order.address,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // ---------------- السعر – نوع الطلب ----------------
          Row(
            children: [
              const Icon(Icons.receipt_long, size: 18, color: Colors.grey),
              const SizedBox(width: 6),
              Text(
                "${order.total.toStringAsFixed(2)} د.ل",
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: brown,
                ),
              ),
              const Spacer(),
              Text(
                order.statusOrder == "pickup" ? "استلام ذاتي" : "توصيل",
                style: const TextStyle(color: Colors.black54, fontSize: 12),
              )
            ],
          ),

          const SizedBox(height: 12),

          // ---------------- أزرار (تفاصيل / تتبع) مثل الصورة ----------------
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: brown.withOpacity(.5), width: 1.2),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  onPressed: () {
                    Get.toNamed('/receiver-order-details', arguments: order);
                  },
                  child: const Text(
                    "تفاصيل",
                    style: TextStyle(
                      color: brown,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: brown,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  onPressed: () {
                    Get.toNamed('/receiver-order-tracking', arguments: order);
                  },
                  child: const Text(
                    "تتبع الطلب",
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          )
        ],
      ),
    );
  }
}
