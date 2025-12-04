// lib/views/receiver/receiver_items_view.dart

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../controllers/receiver_items_controller.dart';
import '../../data/models/item_model.dart';

class ReceiverItemsView extends GetView<ReceiverItemsController> {
  const ReceiverItemsView({super.key});

  static const brown = Color(0xFF6F3F17);
  static const pageBg = Color(0xFFF3F0ED);

  @override
  Widget build(BuildContext context) {
    // تأكيد تسجيل الكونترولر مرة واحدة فقط
    if (!Get.isRegistered<ReceiverItemsController>()) {
      Get.put<ReceiverItemsController>(
        ReceiverItemsController(),
        permanent: false,
      );
    }

    final pad = MediaQuery.of(context).padding;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: pageBg,
        appBar: AppBar(
          backgroundColor: brown,
          centerTitle: true,
          elevation: 0,
          title: const Text(
            'أصناف اليوم',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        body: Obx(() {
          if (controller.loading.value && controller.items.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          if (controller.items.isEmpty) {
            return RefreshIndicator(
              onRefresh: () => controller.fetchItems(force: true),
              child: ListView(
                padding: const EdgeInsets.only(top: 140),
                children: const [
                  Icon(Icons.restaurant_menu, size: 60, color: Colors.grey),
                  SizedBox(height: 15),
                  Center(
                    child: Text(
                      'لا توجد أصناف متاحة حالياً',
                      style: TextStyle(fontSize: 16),
                    ),
                  ),
                ],
              ),
            );
          }

          final hasAnyActive = controller.items.any((it) => it.isActive);
          final busy = controller.bulkBusy.value;

          return Column(
            children: [
              // زر تشغيل/إيقاف جميع الأصناف
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: busy
                        ? null
                        : () async {
                            controller.bulkBusy.value = true;
                            try {
                              final target = !hasAnyActive;
                              final snapshot =
                                  controller.items.toList(); // نسخة آمنة

                              for (final it in snapshot) {
                                if (it.isActive != target) {
                                  await controller.toggleItem(it, target);
                                }
                              }
                            } finally {
                              controller.bulkBusy.value = false;
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          hasAnyActive ? Colors.red.shade600 : brown,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        vertical: 10,
                        horizontal: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : Icon(
                            hasAnyActive
                                ? Icons.visibility_off_rounded
                                : Icons.visibility_rounded,
                          ),
                    label: Text(
                      hasAnyActive
                          ? 'إيقاف جميع الأصناف'
                          : 'تشغيل جميع الأصناف',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 4),

              // شبكة الأصناف
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () => controller.fetchItems(force: true),
                  child: GridView.builder(
                    padding: EdgeInsets.fromLTRB(
                      12,
                      4,
                      12,
                      pad.bottom + 12,
                    ),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 0.62,
                    ),
                    itemCount: controller.items.length,
                    itemBuilder: (_, i) {
                      final it = controller.items[i];
                      return _ItemCard(
                        it: it,
                        onToggle: (v) => controller.toggleItem(it, v),
                        onEditQuota: () => _showQuotaDialog(context, it),
                      );
                    },
                  ),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  Future<void> _showQuotaDialog(BuildContext context, ItemModel it) async {
    final ctrl = TextEditingController(
      text: it.dailyQuota?.toString() ?? '',
    );

    final res = await showDialog<int?>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('تحديد الكمية اليومية'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            hintText: 'اتركه فارغاً لإلغاء الحد اليومي',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () {
              final t = ctrl.text.trim();
              if (t.isEmpty) {
                Navigator.pop(context, null);
              } else {
                Navigator.pop(context, int.tryParse(t) ?? 0);
              }
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );

    await controller.setDailyQuota(it, res);
  }
}

/* ==================== بطاقة الصنف ==================== */

class _ItemCard extends StatelessWidget {
  const _ItemCard({
    required this.it,
    required this.onToggle,
    required this.onEditQuota,
  });

  final ItemModel it;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEditQuota;

  static const brown = Color(0xFF6F3F17);

  @override
  Widget build(BuildContext context) {
    final remain = it.remaining;
    final quota = it.dailyQuota;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(10),
      clipBehavior: Clip.hardEdge,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // السعر + المفتاح
          Row(
            children: [
              Expanded(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: brown,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${it.price.toStringAsFixed(0)} د.ل',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 11,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Transform.scale(
                scale: 0.9,
                child: Switch.adaptive(
                  value: it.isActive,
                  onChanged: onToggle,
                  activeColor: brown,
                ),
              ),
            ],
          ),

          const SizedBox(height: 6),

          // الصورة
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: it.imageUrl.isEmpty
                  ? _empty()
                  : Image.network(
                      it.imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _empty(),
                    ),
            ),
          ),

          const SizedBox(height: 8),

          // الاسم
          Text(
            it.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 13,
            ),
          ),

          const SizedBox(height: 2),

          // الوصف
          Text(
            it.description,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.black54,
              fontSize: 11.5,
            ),
          ),

          const SizedBox(height: 6),

          // التحكم في الكمية اليومية
          InkWell(
            onTap: onEditQuota,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF7F4F0),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.edit_calendar_outlined,
                    size: 18,
                    color: brown,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      quota == null
                          ? 'بدون حدّ يومي'
                          : 'الحد: $quota • المتبقّي: ${remain ?? (quota - it.quotaUsed)}',
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: brown,
                        fontWeight: FontWeight.w700,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Widget _empty() => Container(
        color: const Color(0xFFF2EFEA),
        alignment: Alignment.center,
        child: const Icon(
          Icons.image_not_supported_outlined,
          color: Color(0xFFB88969),
          size: 36,
        ),
      );
}
