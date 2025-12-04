// lib/controllers/AuthController.dart
import 'dart:convert';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import '../core/services/api_service.dart';
import '../core/config/env.dart';

class AdminUser {
  final int id;
  final String name;
  final String phone;
  final String role; // admin | receiver | ...
  final String avatarUrl;

  const AdminUser({
    required this.id,
    required this.name,
    required this.phone,
    required this.role,
    required this.avatarUrl,
  });

  factory AdminUser.fromJson(Map<String, dynamic> j) {
    int i(v) => int.tryParse('${v ?? 0}') ?? 0;
    String s(v) => (v ?? '').toString();

    return AdminUser(
      id: i(j['id']),
      name: s(j['name'] ?? j['username'] ?? j['full_name']),
      phone: s(j['phone']),
      role: s(j['role'] ?? j['type'] ?? ''),
      avatarUrl: s(j['avatar_url'] ?? j['image_url'] ?? j['photo'] ?? ''),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'phone': phone,
        'role': role,
        'avatar_url': avatarUrl,
      };
}

class AuthController extends GetxController {
  final _api = ApiService();
  final _box = GetStorage('auth');

  final Rxn<AdminUser> admin = Rxn<AdminUser>();
  final isBusy = false.obs;

  static const _kToken = 'token';
  static const _kUser = 'user';
  static const _kCacheAt = 'user_cache_at';

  /// TTL (صلاحية الكاش)
  static const Duration _ttl = Duration(minutes: 10);

  String? get token => _box.read<String?>(_kToken);
  bool get isLoggedIn => admin.value != null;

  /// معرف الأدمن (0 إن لم يكن مسجلًا)
  int get userId => admin.value?.id ?? 0;

  /// دور الأدمن كنص ('' إن لم يتوفر)
  String get role => admin.value?.role ?? '';

  /// هل المستخدم مسيَّر كـ admin — فحص آمن
  bool get isAdmin {
    try {
      final r = role.toLowerCase().trim();
      return r == 'admin' || r == 'superadmin' || r == 'owner';
    } catch (_) {
      return false;
    }
  }

  /// رابط الصورة (مصقول)
  String get avatarUrl => admin.value?.avatarUrl ?? '';

  @override
  void onInit() {
    super.onInit();
    _restoreSession();
  }

  // ==========================================================
  //                📌 استرجاع الجلسة من الكاش
  // ==========================================================

  Future<void> _restoreSession() async {
    final t = _box.read<String?>(_kToken);
    final u = _box.read<String?>(_kUser);
    final ts = _box.read<int?>(_kCacheAt);

    if (t != null && u != null) {
      try {
        final user = AdminUser.fromJson(jsonDecode(u));
        admin.value = user;

        // التحقق من صلاحية الكاش (TTL)
        if (ts != null) {
          final savedAt =
              DateTime.fromMillisecondsSinceEpoch(ts, isUtc: false);
          final age = DateTime.now().difference(savedAt);

          if (age > _ttl) {
            // الكاش قديم → حدّث من السيرفر
            _refreshUserData();
          }
        }
      } catch (_) {
        await logout();
      }
    }
  }

  // ==========================================================
  //                     📌 تحديث بيانات الأدمن
  // ==========================================================

  Future<void> _refreshUserData() async {
    try {
      final uid = admin.value?.id;
      if (uid == null || uid == 0) return;

      final res = await _api.get('${Env.base}/get_staff_by_id.php?id=$uid');

      if (res is Map &&
          (res['status'] == 'success' || res['ok'] == true) &&
          (res['data'] is Map || res['data'] is List)) {
        Map<String, dynamic> raw;

        if (res['data'] is Map) {
          raw = Map<String, dynamic>.from(res['data']);
        } else {
          raw = Map<String, dynamic>.from((res['data'] as List).first);
        }

        final refreshed = AdminUser.fromJson(raw);
        admin.value = refreshed;

        // حفظ الجلسة
        await _box.write(_kUser, jsonEncode(refreshed.toJson()));
        await _box.write(_kCacheAt, DateTime.now().millisecondsSinceEpoch);
      }
    } catch (_) {
      // تجاهل الأخطاء الصامتة — لا نريد أن ينهار الـ UI
    }
  }

  // ==========================================================
  //                        📌 استخراج البيانات
  // ==========================================================

  Map<String, dynamic>? _extractUserMap(dynamic res) {
    if (res is Map) {
      if (res['admin'] is Map) return Map<String, dynamic>.from(res['admin']);
      if (res['user'] is Map) return Map<String, dynamic>.from(res['user']);
      if (res['data'] is Map) return Map<String, dynamic>.from(res['data']);
      if (res.containsKey('id')) return Map<String, dynamic>.from(res);
    }
    return null;
  }

  String? _extractToken(dynamic res) {
    if (res is Map) {
      final t = res['token'] ?? res['access_token'];
      if (t != null) return t.toString();
    }
    return null;
  }

  // ==========================================================
  //                           📌 تسجيل الدخول
  // ==========================================================

  Future<bool> login({required String phone, required String password}) async {
    try {
      isBusy(true);

      final res = await _api.postForm(Env.loginAdmin, {
        'phone': phone,
        'password': password,
      });

      if (res is Map && (res['status'] == 'success' || res['ok'] == true)) {
        final userMap = _extractUserMap(res);
        final t = _extractToken(res);

        if (userMap == null) {
          Get.snackbar('خطأ', 'استجابة غير متوقعة من الخادم');
          return false;
        }

        final user = AdminUser.fromJson(userMap);
        admin.value = user;

        if (t != null) await _box.write(_kToken, t);
        await _box.write(_kUser, jsonEncode(user.toJson()));
        await _box.write(
            _kCacheAt, DateTime.now().millisecondsSinceEpoch); // وقت الكاش

        return true;
      }

      Get.snackbar(
        'خطأ',
        (res is Map
                ? (res['message'] ?? 'بيانات الدخول غير صحيحة')
                : 'بيانات الدخول غير صحيحة')
            .toString(),
      );
      return false;
    } catch (e) {
      Get.snackbar('خطأ', 'تعذر الاتصال: $e');
      return false;
    } finally {
      isBusy(false);
    }
  }

  // ==========================================================
  //                           📌 تسجيل الخروج
  // ==========================================================

  Future<void> logout() async {
    await _box.remove(_kToken);
    await _box.remove(_kUser);
    await _box.remove(_kCacheAt);
    admin.value = null;
  }
}
