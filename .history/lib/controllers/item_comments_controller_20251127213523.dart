// lib/controllers/item_comments_controller.dart
import 'dart:convert';
import 'package:get/get.dart';
import '../core/services/api_service.dart';
import '../core/config/env.dart';

class CommentRow {
  final int id;
  final int userId;
  final String userName;
  final String comment;
  final String createdAt;

  CommentRow({
    required this.id,
    required this.userId,
    required this.userName,
    required this.comment,
    required this.createdAt,
  });

  factory CommentRow.fromJson(Map<String, dynamic> j) {
    return CommentRow(
      id: int.tryParse('${j['id'] ?? 0}') ?? 0,
      userId: int.tryParse('${j['user_id'] ?? 0}') ?? 0,
      userName: (j['user_name'] ?? j['username'] ?? j['phone'] ?? 'مستخدم').toString(),
      comment: (j['comment'] ?? '').toString(),
      createdAt: (j['created_at'] ?? j['created_at_at'] ?? '').toString(),
    );
  }
}

class ItemCommentsController extends GetxController {
  final _api = ApiService();

  final loading = false.obs;
  final itemId = 0.obs;
  final comments = <CommentRow>[].obs;

  // مفتاح الأدمن للتوضيح (بدّل لمنظومة المصادقة الواقعية)
  final adminKey = ''.obs; // ضع المفتاح هنا أو اجلبه من AuthController/GetStorage

  Future<void> load(int forItemId) async {
    itemId.value = forItemId;
    await fetchComments();
  }

  Future<void> fetchComments() async {
    if (itemId.value <= 0) return;
    try {
      loading(true);
      final res = await _api.get(
        Env.itemComments,
        query: {'item_id': '${itemId.value}'},
      );

      dynamic root = res;
      if (res is String) {
        try {
          root = jsonDecode(res);
        } catch (_) {}
      }

      final listRaw = (root is Map && root['comments'] is List)
          ? root['comments'] as List
          : (root is List ? root : const <dynamic>[]);

      final list = listRaw
          .map((e) => CommentRow.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      comments.assignAll(list);
    } catch (e) {
      Get.snackbar('خطأ', 'تعذّر جلب التعليقات');
    } finally {
      loading(false);
    }
  }

  /// حذف تعليق (ضمان صلاحية الأدمن مُنفذ من الـ PHP endpoint)
  Future<bool> deleteComment(int commentId) async {
    try {
      final res = await _api.postForm(
        Env.adminDeleteComment,
        {
          'comment_id': '$commentId',
          // أرسل مفتاح الأدمن إن كنت تستخدم ADMIN_KEY في الـ PHP
          'admin_key': adminKey.value,
        },
      );

      // التعامل مع الرد بالشكل المرن
      final ok = (res is Map && (res['ok'] == true || res['status'] == 'success'))
          || (res is String && res.contains('"ok":true'));

      if (ok) {
        comments.removeWhere((c) => c.id == commentId);
        Get.snackbar('تم', 'تم حذف التعليق', snackPosition: SnackPosition.BOTTOM);
        return true;
      } else {
        final msg = (res is Map && res['error'] != null) ? '${res['error']}' : 'فشل حذف التعليق';
        Get.snackbar('خطأ', msg, snackPosition: SnackPosition.BOTTOM);
        return false;
      }
    } catch (e) {
      Get.snackbar('خطأ', 'تعذّر الحذف: $e', snackPosition: SnackPosition.BOTTOM);
      return false;
    }
  }
}
