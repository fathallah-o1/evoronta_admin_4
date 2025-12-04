// lib/controllers/users_controller.dart
import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../core/services/api_service.dart';
import '../core/config/env.dart';
import '../data/models/user_model.dart';

class UsersController extends GetxController with WidgetsBindingObserver {
  final _api = ApiService();

  final loading = false.obs;
  final users = <UserModel>[].obs;
  final lastError = ''.obs;

  Timer? _auto; // تحديث دوري
  final _interval = const Duration(seconds: 15);

  /* ===================== كـــاش (RAM) لقائمة المستخدمين ===================== */

  static List<UserModel>? _usersCache;
  static DateTime? _usersCacheAt;
  static const Duration _cacheTTL = Duration(seconds: 20);

  bool get _hasValidCache {
    if (_usersCache == null || _usersCacheAt == null) return false;
    return DateTime.now().difference(_usersCacheAt!) < _cacheTTL;
  }

  void _updateCacheFromList(List<UserModel> list) {
    _usersCache = List<UserModel>.from(list);
    _usersCacheAt = DateTime.now();
  }

  @override
  void onInit() {
    super.onInit();
    fetchUsers(); // أول تحميل
  }

  @override
  void onReady() {
    super.onReady();
    // تحميل إضافي عند أول جاهزية (لو رجعت الصفحة من الكاش)
    fetchUsers(silent: true);

    WidgetsBinding.instance.addObserver(this);

    // تحديث تلقائي كل X ثوانٍ أثناء بقاء الصفحة
    _auto?.cancel();
    _auto = Timer.periodic(_interval, (_) {
      // التحديث الدوري يستخدم الكاش إن كان صالحًا
      fetchUsers(silent: true);
    });
  }

  @override
  void onClose() {
    _auto?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.onClose();
  }

  // لما ترجع من الخلفية -> حدّث
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      fetchUsers(silent: true);
    }
  }

  /// إعادة التحميل يدويًا (Pull-to-Refresh) مع تجاهل الكاش
  Future<void> refreshUsers() => fetchUsers(silent: true, force: true);

  /// جلب المستخدمين (يدعم الكاش + خيار force لكسر الكاش)
  Future<void> fetchUsers({bool silent = false, bool force = false}) async {
    try {
      // 1) لو عندنا كاش حديث والقائمة الحالية فاضية أو مش محتاجين إجبار -> استخدم الكاش
      if (!force && _hasValidCache) {
        if (users.isEmpty) {
          users.assignAll(_usersCache!);
        } else {
          // لو فيه بيانات، نحدّثها من الكاش (في حال تم تعديلها محلياً)
          users.assignAll(_usersCache!);
        }
        return;
      }

      if (!silent) loading(true);
      lastError.value = '';

      final data = await _api.get(
        Env.usersList,
        // t لكسر أي كاش وسيط/سيرفر (كاشنا الأساسي في RAM)
        query: {'t': DateTime.now().millisecondsSinceEpoch.toString()},
      );

      // ندعم أكثر من شكل للجذر
      final List listRaw = (data is List)
          ? data
          : (data is Map && data['data'] is List)
              ? data['data'] as List
              : (data is Map && data['users'] is List)
                  ? data['users'] as List
                  : const <dynamic>[];

      final list = listRaw
          .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e))
          .map(UserModel.fromJson)
          .toList();

      users.assignAll(list);

      // 🔹 تحديث الكاش
      _updateCacheFromList(list);
    } catch (e) {
      lastError.value = e.toString();
      if (!silent) {
        Get.snackbar(
          'خطأ',
          'تعذّر تحميل المستخدمين',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } finally {
      if (!silent) loading(false);
    }
  }

  /// تحديث عنصر واحد محليًا (بدون انتظار الشبكة)
  void _upsertLocal({
    required int userId,
    bool? isBanned,
    String? bannedReason,
  }) {
    final idx = users.indexWhere((u) => u.id == userId);
    if (idx == -1) return;

    final u = users[idx];
    final updated = u.copyWith(
      // copyWith في الموديل يحتوي username وما إلى ذلك، هنا نعدل فقط حقول الحظر
      isBanned: isBanned ?? u.isBanned,
      bannedReason: bannedReason ?? u.bannedReason,
    );
    users[idx] = updated;
    users.refresh();

    // 🔹 حدّث الكاش أيضاً لو موجود
    if (_usersCache != null) {
      final cIdx = _usersCache!.indexWhere((e) => e.id == userId);
      if (cIdx != -1) {
        _usersCache![cIdx] = updated;
      }
      _usersCacheAt = DateTime.now();
    }
  }

  /// تقييد/إلغاء تقييد مستخدم ثم تحديث القائمة مباشرة
  Future<void> toggleBan({
    required int userId,
    required bool ban,
    String reason = '',
  }) async {
    try {
      await _api.postForm(Env.updateuserban, {
        'user_id': '$userId',
        'is_banned': ban ? '1' : '0',
        'banned_reason': reason,
        't': DateTime.now().millisecondsSinceEpoch.toString(),
      });

      // 🔹 تحديث محلي متفائل فورًا (حتى لا “يرجع نشط” للحظات)
      _upsertLocal(
        userId: userId,
        isBanned: ban,
        bannedReason: ban ? reason : '',
      );

      // 🔹 ننتظر جزءًا من الثانية لضمان كتابة الـ DB ثم نجلب من جديد (مع force)
      await Future.delayed(const Duration(milliseconds: 250));
      await fetchUsers(silent: true, force: true);

      Get.snackbar(
        'تم',
        ban ? 'تم تقييد المستخدم' : 'تم إلغاء التقييد',
        snackPosition: SnackPosition.BOTTOM,
      );
    } catch (e) {
      Get.snackbar(
        'خطأ',
        'تعذّر تعديل حالة المستخدم: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }
}
