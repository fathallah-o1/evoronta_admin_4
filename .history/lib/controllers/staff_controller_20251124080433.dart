import 'package:flutter/material.dart';
import 'package:get/get.dart';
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
  final phoneCtrl = TextInputType.phone;
  final phoneTextCtrl = TextEditingController();
  final passTextCtrl = TextEditingController();
  final selectedRole = 'admin'.obs; // admin | receiver
  final active = true.obs;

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
      'تحديث حالة الطلب (اختياري حسب سيرفرك)',
    ],
  };

  @override
  void onInit() {
    super.onInit();
    fetchStaff();
  }

  /* ====== API ====== */
  Future<void> fetchStaff() async {
    try {
      loading(true);
      final res = await _api.get(Env.staffList);
      final raw = (res is Map && res['data'] is List)
          ? (res['data'] as List)
          : (res is List ? res : const <dynamic>[]);
      final items = raw
          .map((e) => StaffModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      list.assignAll(items);
      filtered.assignAll(items);
    } catch (e) {
      Get.snackbar(
        'خطأ',
        'تعذر تحميل الطاقم: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
      list.clear();
      filtered.clear();
    } finally {
      loading(false);
    }
  }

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
      Get.snackbar(
        'تنبيه',
        'املأ الاسم والهاتف وكلمة المرور',
        snackPosition: SnackPosition.BOTTOM,
      );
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
        Get.snackbar('خطأ', msg, snackPosition: SnackPosition.BOTTOM);
        return false;
      }

      await fetchStaff();
      resetForm();
      return true;
    } catch (e) {
      Get.snackbar(
        'خطأ',
        'تعذر الاتصال: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    } finally {
      saving(false);
    }
  }

  Future<bool> deleteStaff(StaffModel s) async {
    try {
      final res = await _api.postForm(Env.staffDelete, {'id': '${s.id}'});
      final ok =
          (res is Map && (res['status'] == 'success' || res['ok'] == true));
      if (ok) {
        list.removeWhere((e) => e.id == s.id);
        filtered.removeWhere((e) => e.id == s.id);
        return true;
      } else {
        final msg =
            (res is Map ? (res['message'] ?? res['error']) : res)?.toString() ??
            'تعذر الحذف';
        Get.snackbar('خطأ', msg, snackPosition: SnackPosition.BOTTOM);
        return false;
      }
    } catch (e) {
      Get.snackbar(
        'خطأ',
        'تعذر الاتصال: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    }
  }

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
        }
        return true;
      } else {
        final msg =
            (res is Map ? (res['message'] ?? res['error']) : res)?.toString() ??
            'تعذر التحديث';
        Get.snackbar('خطأ', msg, snackPosition: SnackPosition.BOTTOM);
        return false;
      }
    } catch (e) {
      Get.snackbar(
        'خطأ',
        'تعذر الاتصال: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    }
  }
}
