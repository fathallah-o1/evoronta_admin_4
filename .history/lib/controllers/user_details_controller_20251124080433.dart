import 'dart:convert';
import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../core/services/api_service.dart';
import '../core/config/env.dart';
import '../data/models/order_model.dart';
import 'users_controller.dart'; // لتحديث قائمة المستخدمين بعد التقييد/الإلغاء

class UserDetailsController extends GetxController with WidgetsBindingObserver {
  UserDetailsController(this.userId, {this.initialName, this.initialPhone});

  // ===== params =====
  final int userId;
  final String? initialName;
  final String? initialPhone;

  // ===== services =====
  final _api = ApiService();

  // ===== user fields =====
  final name = ''.obs;
  final phone = ''.obs;
  final isBanned = false.obs;
  final bannedReason = ''.obs;

  // ===== orders =====
  final loading = false.obs;
  final orders = <OrderModel>[].obs;

  int get ordersCount => orders.length;

  // مانع سباق بسيط بعد التقييد/الإلغاء
  DateTime? _holdBanUntil;

  @override
  void onInit() {
    super.onInit();
    name.value = initialName ?? '';
    phone.value = initialPhone ?? '';
  }

  @override
  void onReady() {
    super.onReady();
    // راقب دورة حياة التطبيق لتحديث البيانات عند العودة من الخلفية
    WidgetsBinding.instance.addObserver(this);
    loadAll();
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    // عند الخروج من الصفحة حدّث قائمة المستخدمين إن كانت مفتوحة
    if (Get.isRegistered<UsersController>()) {
      Get.find<UsersController>().refreshUsers();
    }
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // لما ترجع من الخلفية، حمّل من جديد (يكسر الكاش)
      loadAll();
    }
  }

  Future<void> loadAll() async {
    await fetchUser();
    await fetchUserOrders(silent: true);
  }

  /// يجلب بيانات المستخدم (يدعم أكثر من شكل للـ API) + كسر كاش
  Future<void> fetchUser() async {
    try {
      final res = await _api.get(
        Env.userById,
        query: {
          'user_id': '$userId',
          't': DateTime.now().millisecondsSinceEpoch.toString(),
        },
      );

      final obj = (res is String) ? jsonDecode(res) : res;

      Map<String, dynamic>? data;
      if (obj is Map) {
        if (obj['data'] is Map) {
          data = Map<String, dynamic>.from(obj['data']);
        } else if (obj['user'] is Map) {
          data = Map<String, dynamic>.from(obj['user']);
        } else {
          final cand = <String>['id', 'username', 'name', 'phone', 'is_banned'];
          if (cand.any(obj.containsKey)) {
            data = Map<String, dynamic>.from(obj);
          }
        }
      }

      if (data != null) {
        name.value = (data['username'] ?? data['name'] ?? name.value)
            .toString();
        phone.value = (data['phone'] ?? phone.value).toString();

        // === أهم تعديل: لا نُغيّر isBanned إلا إذا أرجع الخادم الحقل فعلاً ===
        final rawBan = (data.containsKey('is_banned')
            ? data['is_banned']
            : (data.containsKey('banned')
                  ? data['banned']
                  : (data.containsKey('blocked') ? data['blocked'] : null)));

        if (rawBan != null) {
          final s = (rawBan is bool)
              ? (rawBan ? '1' : '0')
              : rawBan.toString().toLowerCase().trim();
          final serverBan = (s == '1' || s == 'true');

          // لو فيه قفل مؤقت بعد عملية toggleBan، امنع قلب الحالة عكسًا خلال نافذة قصيرة
          final now = DateTime.now();
          if (_holdBanUntil == null || now.isAfter(_holdBanUntil!)) {
            isBanned.value = serverBan;
          } else {
            // أثناء القفل، لا نسمح بتغيير الحالة إلا إذا كانت نفس القيمة المحلية
            // (من باب الأمان نُبقي الحالية)
          }
        }
        // سبب الحظر (لو موجود)
        if (data.containsKey('banned_reason') ||
            data.containsKey('ban_reason')) {
          bannedReason.value =
              (data['banned_reason'] ?? data['ban_reason'] ?? '').toString();
        }

        // لو الـ endpoint يرجّع الطلبات أيضاً
        final rawOrders = (data['orders'] is List)
            ? (data['orders'] as List)
            : (obj is Map && obj['orders'] is List
                  ? obj['orders'] as List
                  : null);
        if (rawOrders != null) {
          orders.assignAll(
            rawOrders
                .map((e) => OrderModel.fromJson(Map<String, dynamic>.from(e)))
                .toList(),
          );
        }
      }
    } catch (_) {
      // تجاهل بهدوء
    }
  }

  /// يجلب طلبات المستخدم + كسر كاش
  Future<void> fetchUserOrders({bool silent = false}) async {
    if (!silent) loading(true);
    try {
      final res = await _api.get(
        Env.userOrders,
        query: {
          'user_id': '$userId',
          't': DateTime.now().millisecondsSinceEpoch.toString(),
        },
      );

      dynamic root = res;
      if (res is String) {
        try {
          root = jsonDecode(res);
        } catch (_) {}
      }

      final listRaw = (root is Map && root['data'] is List)
          ? root['data'] as List
          : (root is Map && root['orders'] is List)
          ? root['orders'] as List
          : (root is List ? root : const <dynamic>[]);

      final list = listRaw
          .map((e) => OrderModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      orders.assignAll(list);
    } finally {
      if (!silent) loading(false);
    }
  }

  /// ترجمة حالة الطلب للعربي
  String statusArabic(String? s) {
    final x = (s ?? '').toLowerCase().trim();
    switch (x) {
      case 'pending':
        return 'معلّق';
      case 'accepted':
      case 'processing':
      case 'preparing':
        return 'جاري التحضير';
      case 'assigned':
      case 'onway':
      case 'delivering':
        return 'جاري التوصيل';
      case 'delivered':
        return 'تم التسليم';
      case 'rejected':
      case 'cancelled':
        return 'أُلغي';
      default:
        return s ?? '-';
    }
  }

  /// تقييد/إلغاء تقييد المستخدم ثم إعادة الجلب وتحديث قائمة المستخدمين
  Future<void> toggleBan({String reason = ''}) async {
    final next = !isBanned.value;
    try {
      final res = await _api.postForm(Env.updateuserban, {
        'user_id': '$userId',
        'is_banned': next ? '1' : '0',
        if (reason.isNotEmpty) 'banned_reason': reason,
        't': DateTime.now().millisecondsSinceEpoch.toString(),
      });

      final obj = (res is String) ? jsonDecode(res) : res;
      final ok =
          (obj is Map) &&
          ((obj['ok'] == true) ||
              (obj['status']?.toString().toLowerCase() == 'success') ||
              (obj['status']?.toString() == '1'));

      if (!ok) throw 'تعذّر تحديث حالة التقييد';

      // عدّل الحالة محليًا مباشرة
      isBanned.value = next;
      bannedReason.value = next ? reason : '';

      // قفل منع تحديث عكسي لمدة قصيرة تحسّبًا لسباق طلبات
      _holdBanUntil = DateTime.now().add(const Duration(seconds: 2));

      // انتظر لحظة لضمان كتابة الـ DB، ثم أعد الجلب من السيرفر (بدون كاش)
      await Future.delayed(const Duration(milliseconds: 250));
      await fetchUser();

      // حدّث شاشة القائمة فورًا (إن كانت موجودة)
      if (Get.isRegistered<UsersController>()) {
        await Get.find<UsersController>().refreshUsers();
      }

      Get.snackbar(
        'تم',
        next ? 'تم تقييد المستخدم' : 'تم إلغاء التقييد',
        snackPosition: SnackPosition.BOTTOM,
      );
    } catch (e) {
      Get.snackbar('خطأ', '$e', snackPosition: SnackPosition.BOTTOM);
    }
  }
}
