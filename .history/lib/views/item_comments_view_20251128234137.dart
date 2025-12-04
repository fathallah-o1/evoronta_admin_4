import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iforenta_admin_2/core/routes/app_routes.dart';
import '../controllers/item_comments_controller.dart';
import '../controllers/AuthController.dart';

class ItemCommentsView extends StatelessWidget {
  final int itemId;
  const ItemCommentsView({super.key, required this.itemId});

  @override
  Widget build(BuildContext context) {
    final c =
        Get.put(ItemCommentsController(itemId), tag: 'item_comments_$itemId');

    final auth =
        Get.isRegistered<AuthController>() ? Get.find<AuthController>() : null;
    final bool isAdmin = auth?.isAdmin ?? true;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('تعليقات الصنف'),
          backgroundColor: const Color(0xFF6F3F17),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: () => c.fetchComments(force: true),
            )
          ],
        ),
        body: Obx(() {
          if (c.loading.value) {
            return const Center(child: CircularProgressIndicator());
          }

          if (c.comments.isEmpty) {
            return const Center(child: Text('لا توجد تعليقات بعد'));
          }

          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: c.comments.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (ctx, i) {
              final cm = c.comments[i];
              return Card(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              cm.userName,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w900),
                            ),
                          ),
                          Text(
                            cm.createdAt,
                            style: const TextStyle(
                                fontSize: 12, color: Colors.grey),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(cm.comment),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (isAdmin) ...[
                            // 🔥 تعديل زر الحذف هنا فقط
                            TextButton.icon(
                              onPressed: () {
                                Get.defaultDialog(
                                  title: 'تأكيد الحذف',
                                  middleText: 'هل تريد حذف هذا التعليق؟',
                                  textConfirm: 'حذف',
                                  textCancel: 'إلغاء',
                                  confirmTextColor: Colors.white,
                                  buttonColor: Colors.red,
                                  onConfirm: () async {
                                    // نقفل الديالوج
                                    Get.back();
                                    // ننفذ الحذف فعلياً
                                    await c.deleteComment(
                                      commentId: cm.id,
                                      userId: cm.userId,
                                    );
                                  },
                                );
                              },
                              icon: const Icon(
                                Icons.delete_forever,
                                color: Colors.red,
                              ),
                              label: const Text(
                                'حذف',
                                style: TextStyle(color: Colors.red),
                              ),
                            ),
                            const SizedBox(width: 8),
                            TextButton.icon(
                              onPressed: () {
                                Get.toNamed(
                                  Routes.userDetails,
                                  arguments: {
                                    'id': cm.userId,
                                    'name': cm.userName,
                                  },
                                );
                              },
                              icon: const Icon(Icons.person_outline),
                              label: const Text('حساب صاحب التعليق'),
                            ),
                          ],
                        ],
                      )
                    ],
                  ),
                ),
              );
            },
          );
        }),
      ),
    );
  }
}
