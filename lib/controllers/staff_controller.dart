import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import '../core/services/api_service.dart';
import '../core/config/env.dart';
import '../data/models/staff_model.dart';

class StaffController extends GetxController {
  final _api = ApiService();

  // حالة
  final loading = false.obs;
  final saving = false.obs;

  // بيانات
  final list = <StaffModel>[].obs;
  final filtered = <StaffModel>[].obs;

  // بحث
  final searchCtrl = TextEditingController();

  // فورم الإضافة
  final nameCtrl = TextEditingController();
  final phoneTextCtrl = TextEditingController();
  final passTextCtrl = TextEditingController();
  final selectedRole = 'admin'.obs;
  final active = true.obs;

  // ================ 🔥 الكاش (RAM) ================
  static List<StaffModel>? _cacheList;
  static DateTime? _cacheTime;
  static const Duration _ttl = Duration(seconds: 60);

  bool _isFresh(DateTime? t) =>
      t != null && DateTime.now().difference(t) < _ttl;

  // ================ 🔥 الكاش الدائم (GetStorage) ================
  static const String _boxName = 'admin_cache';
  static const String _keyStaff = 'staff_list';
  static const String _keyTime = 'staff_list_time';

  final GetStorage _box = GetStorage(_boxName);

  // صلاحيات العرض النصي
  static const Map<String, List<String>> rolePermissions = {
    'admin': [
      'لوحة التحكم',
      'إدارة الأصناف/الأقسام/العروض',
      'إدارة الطلبات',
      'إدارة المستخدمين والسائقين',
      'إدارة الطاقم',
    ],
    'receiver': [
      'استقبال الطلبات',
      'عرض وتتبع الطلبات',
      'تحديث حالة الطلب',
    ],
  };

  @override
  void onInit() {
    super.onInit();
    _loadPersistentCache(); // عرض مباشر
    fetchStaff();           // تحديث من السيرفر
  }

  /* ============================================================
                       🔥 Load Persistent Cache
     ============================================================ */
  void _loadPersistentCache() {
    try {
      final rawList = _box.read(_keyStaff);
      final rawTime = _box.read(_keyTime);
      if (rawList == null || rawTime == null) return;

      List listJson;

      if (rawList is String) {
        listJson = (jsonDecode(rawList) as List);
      } else if (rawList is List) {
        listJson = rawList;
      } else {
        return;
      }

      final listOut = listJson
          .map((e) => StaffModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      DateTime? t;
      if (rawTime is int) {
        t = DateTime.fromMillisecondsSinceEpoch(rawTime);
      } else if (rawTime is String) {
        t = DateTime.tryParse(rawTime);
      }

      // تعبئة الواجهة
      list.assignAll(listOut);
      filtered.assignAll(listOut);

      // تعبئة كاش RAM
      _cacheList = listOut;
      _cacheTime = t;
    } catch (_) {}
  }

  /* ============================================================
                       🔥 Save Persistent Cache
     ============================================================ */
  void _savePersistentCache() {
    try {
      final data = list.map((e) => e.toJson()).toList();

      _box.write(_keyStaff, data);
      _box.write(_keyTime,
          _cacheTime?.millisecondsSinceEpoch ?? DateTime.now().millisecondsSinceEpoch);
    } catch (_) {}
  }

  /* ============================================================
                            🔥 fetchStaff
     ============================================================ */
  Future<void> fetchStaff() async {
    // 1️⃣ كاش RAM
    if (_cacheList != null && _isFresh(_cacheTime)) {
      list.assignAll(_cacheList!);
      filtered.assignAll(_cacheList!);
      return;
    }

    try {
      loading(true);

      // 2️⃣ بيانات من السيرفر
      final res = await _api.get(Env.staffList);

      final raw = (res is Map && res['data'] is List)
          ? (res['data'] as List)
          : (res is List ? res : const <dynamic>[]);

      final items = raw
          .map((e) => StaffModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      list.assignAll(items);
      filtered.assignAll(items);

      // 3️⃣ حدّث كاش RAM
      _cacheList = List<StaffModel>.from(items);
      _cacheTime = DateTime.now();

      // 4️⃣ خزّنه في التخزين الدائم
      _savePersistentCache();
    } catch (e) {
      Get.snackbar(
        'خطأ',
        'تعذر تحميل الطاقم: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      loading(false);
    }
  }

  /* ============================================================
                          🔍 فلترة البحث
     ============================================================ */
  void onSearchChanged(String q) {
    q = q.trim();
    if (q.isEmpty) {
      filtered.assignAll(list);
      return;
    }

    filtered.assignAll(
      list.where(
        (s) =>
            s.name.contains(q) ||
            s.phone.contains(q) ||
            s.role.contains(q) ||
            s.id.toString() == q,
      ),
    );
  }

  /* ============================================================
                           🔥 الإضافة
     ============================================================ */
  void resetForm() {
    nameCtrl.clear();
    phoneTextCtrl.clear();
    passTextCtrl.clear();
    selectedRole.value = 'admin';
    active.value = true;
  }

  Future<bool> addStaff() async {
    final name = nameCtrl.text.trim();
    final phone = phoneTextCtrl.text.trim();
    final pass = passTextCtrl.text.trim();
    final role = selectedRole.value;

    if (name.isEmpty || phone.isEmpty || pass.isEmpty) {
      Get.snackbar('تنبيه', 'املأ الاسم والهاتف وكلمة المرور');
      return false;
    }

    try {
      saving(true);

      final res = await _api.postForm(Env.staffAdd, {
        'name': name,
        'phone': phone,
        'password': pass,
        'role': role,
        'is_active': active.value ? '1' : '0',
      });

      final ok =
          (res is Map && (res['status'] == 'success' || res['ok'] == true));

      if (!ok) {
        final msg =
            (res is Map ? (res['message'] ?? res['error']) : res)?.toString() ??
                'فشل الإضافة';
        Get.snackbar('خطأ', msg);
        return false;
      }

      await fetchStaff(); // تحديث القائمة + الكاش
      resetForm();
      return true;
    } catch (e) {
      Get.snackbar('خطأ', 'تعذر الاتصال: $e');
      return false;
    } finally {
      saving(false);
    }
  }

  /* ============================================================
                           🔥 الحذف
     ============================================================ */
  Future<bool> deleteStaff(StaffModel s) async {
    try {
      final res = await _api.postForm(Env.staffDelete, {'id': '${s.id}'});
      final ok =
          (res is Map && (res['status'] == 'success' || res['ok'] == true));

      if (ok) {
        list.removeWhere((e) => e.id == s.id);
        filtered.removeWhere((e) => e.id == s.id);

        // تحديث الكاش
        _cacheList = List<StaffModel>.from(list);
        _cacheTime = DateTime.now();
        _savePersistentCache();

        return true;
      } else {
        final msg =
            (res is Map ? (res['message'] ?? res['error']) : res)?.toString() ??
                'تعذر الحذف';
        Get.snackbar('خطأ', msg);
        return false;
      }
    } catch (e) {
      Get.snackbar('خطأ', 'تعذر الاتصال: $e');
      return false;
    }
  }

  /* ============================================================
                          🔥 تحديث الدور
     ============================================================ */
  Future<bool> updateRole(StaffModel s, String newRole) async {
    try {
      final res = await _api.postForm(Env.staffUpdateRole, {
        'id': '${s.id}',
        'role': newRole,
      });

      final ok =
          (res is Map && (res['status'] == 'success' || res['ok'] == true));

      if (ok) {
        final idx = list.indexWhere((e) => e.id == s.id);
        if (idx != -1) {
          final updated = list[idx].copyWith(role: newRole);
          list[idx] = updated;

          final fIdx = filtered.indexWhere((e) => e.id == s.id);
          if (fIdx != -1) filtered[fIdx] = updated;

          // تحديث الكاش
          _cacheList = List<StaffModel>.from(list);
          _cacheTime = DateTime.now();
          _savePersistentCache();
        }

        return true;
      } else {
        final msg =
            (res is Map ? (res['message'] ?? res['error']) : res)?.toString() ??
                'تعذر التحديث';
        Get.snackbar('خطأ', msg);
        return false;
      }
    } catch (e) {
      Get.snackbar('خطأ', 'تعذر الاتصال: $e');
      return false;
    }
  }
}
