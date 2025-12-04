// lib/views/item_comments_view.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/item_comments_controller.dart';

class ItemCommentsView extends StatelessWidget {
  final int itemId;
  const ItemCommentsView({super.key, required this.itemId});

  @override
  Widget build(BuildContext context) {
    final c = Get.put(ItemCommentsController());
    // مثال: ضبط مفتاح الأدمن من GetStorage أو AuthController
    // c.adminKey.value = Get.find<AuthController>().adminKey ?? '';

    // حمّل التعليقات
    WidgetsBinding.instance.addPostFrameCallback((_) {
      c.load(itemId);
    });

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('التعليقات'),
          backgroundColor: const Color(0xFF6F3F17),
        ),
        body: Obx(() {
          if (c.loading.value) {
            return const Center(child: CircularProgressIndicator());
          }
          if (c.comments.isEmpty) {
            return const Center(child: Text('لا توجد تعليقات'));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: c.comments.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (ctx, i) {
              final cm = c.comments[i];
              return Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  title: Text(cm.userName, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 6),
                      Text(cm.comment),
                      const SizedBox(height: 8),
                      Text(cm.createdAt, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                    ],
                  ),
                  trailing: PopupMenuButton<int>(
                    onSelected: (v) async {
                      if (v == 1) {
                        final ok = await Get.dialog<bool>(
                          AlertDialog(
                            title: const Text('تأكيد الحذف'),
                            content: const Text('هل تريد حذف هذا التعليق؟'),
                            actions: [
                              TextButton(onPressed: () => Get.back(false), child: const Text('إلغاء')),
                              ElevatedButton(onPressed: () => Get.back(true), child: const Text('حذف')),
                            ],
                          ),
                        );
                        if (ok == true) {
                          await c.deleteComment(cm.id);
                        }
                      } else if (v == 2) {
                        // ممكن تضيف نافذة لرؤية ملف صاحب التعليق أو الانتقال إلى ملفه
                        Get.snackbar('المستخدم', 'ID: ${cm.userId}\nالاسم: ${cm.userName}',
                            snackPosition: SnackPosition.BOTTOM);
                      }
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(value: 2, child: Text('عرض صاحب التعليق')),
                      const PopupMenuItem(value: 1, child: Text('حذف التعليق')),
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
