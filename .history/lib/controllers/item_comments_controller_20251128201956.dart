import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import '../core/services/api_service.dart';
import '../core/config/env.dart';

class CommentModel {
  final int id;
  final int userId;
  final String userName;
  final String comment;
  final String createdAt;

  CommentModel({
    required this.id,
    required this.userId,
    required this.userName,
    required this.comment,
    required this.createdAt,
  });

  factory CommentModel.fromJson(Map<String, dynamic> j) => CommentModel(
        id: int.tryParse('${j['id'] ?? 0}') ?? 0,
        userId: int.tryParse('${j['user_id'] ?? 0}') ?? 0,
        userName:
            (j['user_name'] ?? j['username'] ?? j['phone'] ?? 'مستخدم').toString(),
        comment: (j['comment'] ?? '').toString(),
        createdAt: (j['created_at'] ?? '').toString(),
      );
}

class ItemCommentsController extends GetxController {
  final int itemId;
  ItemCommentsController(this.itemId);

  final _api = ApiService();

  final loading = false.obs;
  final comments = <CommentModel>[].obs;

  @override
  void onInit() {
    super.onInit();
    fetchComments();
  }

  Future<void> fetchComments({bool force = false}) async {
    try {
      loading.value = true;

      final res = await _api.get(
        Env.itemComments,
        query: {
          'item_id': '$itemId',
          't': DateTime.now().millisecondsSinceEpoch.toString(),
        },
      );

      dynamic root = res;

      if (res is String) {
        try {
          root = jsonDecode(res);
        } catch (e) {
          if (kDebugMode) {
            print('itemComments decode error: $e');
            print('raw response: $res');
          }
          root = {};
        }
      }

      // ✅ لو الـ API رجّع ok:false نظهر الخطأ
      if (root is Map && root['ok'] == false) {
        final msg = (root['error'] ?? root['message'] ?? 'فشل جلب التعليقات')
            .toString();
        if (kDebugMode) {
          print('itemComments api error: $msg');
          print('root: $root');
        }
        Get.snackbar('خطأ', msg);
      }

      List listRaw;
      if (root is Map && root['comments'] is List) {
        listRaw = root['comments'] as List;
      } else if (root is List) {
        listRaw = root;
      } else {
        listRaw = const [];
      }

      final List<CommentModel> list = [];

      for (final e in listRaw) {
        if (e is Map) {
          try {
            list.add(
              CommentModel.fromJson(
                Map<String, dynamic>.from(e as Map<dynamic, dynamic>),
              ),
            );
          } catch (err) {
            if (kDebugMode) {
              print('itemComments parse one error: $err');
              print('bad element: $e');
            }
          }
        }
      }

      comments.assignAll(list);
    } catch (e) {
      Get.snackbar('خطأ', 'تعذر جلب التعليقات');
      if (kDebugMode) print('fetchComments error: $e');
    } finally {
      loading.value = false;
    }
  }

  Future<bool> deleteComment(
      {required int commentId, required int userId}) async {
    try {
      final res = await _api.postForm(
        Env.adminDeleteComment,
        {
          'comment_id': '$commentId',
          'user_id': '$userId',
          'admin_key': Env.adminToken,
        },
      );

      bool ok = false;
      String msg = 'حدث خطأ غير متوقع';

      if (res is Map) {
        ok = (res['ok'] == true ||
            res['status'] == 'success' ||
            res['status'] == 1 ||
            res['deleted_id'] != null);
        msg = (res['error'] ?? res['message'] ?? msg).toString();
      } else if (res != null) {
        msg = res.toString();
      }

      if (ok) {
        comments.removeWhere((c) => c.id == commentId);
        Get.snackbar('تم', 'تم حذف التعليق',
            snackPosition: SnackPosition.BOTTOM);
        return true;
      } else {
        Get.snackbar('خطأ', msg);
        return false;
      }
    } catch (e) {
      Get.snackbar('خطأ', 'فشل الاتصال في حذف التعليق');
      if (kDebugMode) print('deleteComment error: $e');
      return false;
    }
  }
}
