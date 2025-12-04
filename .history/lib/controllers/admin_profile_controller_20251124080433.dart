import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../core/services/api_service.dart';
import '../core/config/env.dart';
import '../data/models/staff_model.dart';

class AdminProfileController extends GetxController {
  final _api = ApiService();

  final loading = false.obs;
  final saving = false.obs;
  final admin = Rxn<StaffModel>(); // البيانات الحالية للأدمن

  // فورم تغيير كلمة السر
  final curPassCtrl = TextEditingController();
  final newPassCtrl = TextEditingController();
  final confirmPassCtrl = TextEditingController();

  Future<void> fetchAdminById(int id) async {
    try {
      loading(true);
      final res = await _api.get('${Env.base}/get_staff_by_id.php?id=$id');
      if (res is Map && res['status'] == 'success' && res['data'] is Map) {
        admin.value = StaffModel.fromJson(
          Map<String, dynamic>.from(res['data']),
        );
      } else if (res is Map &&
          res['status'] == 'success' &&
          res['data'] is List) {
        // بعض السكربتات ترجع قائمة
        final list = (res['data'] as List);
        if (list.isNotEmpty) {
          admin.value = StaffModel.fromJson(
            Map<String, dynamic>.from(list.first),
          );
        }
      }
    } catch (e) {
      Get.snackbar(
        'خطأ',
        'تعذر تحميل بيانات الأدمن: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      loading(false);
    }
  }

  /// تحقق من الحقول محلياً ثم اطلب تغيير كلمة السر من السيرفر
  Future<bool> changePassword() async {
    final cur = curPassCtrl.text.trim();
    final np = newPassCtrl.text.trim();
    final cp = confirmPassCtrl.text.trim();

    if (np.length < 6) {
      Get.snackbar(
        'خطأ',
        'كلمة السر الجديدة يجب أن تكون 6 أحرف على الأقل',
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    }
    if (np != cp) {
      Get.snackbar(
        'خطأ',
        'تأكيد كلمة السر غير مطابق',
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    }
    final adm = admin.value;
    if (adm == null) {
      Get.snackbar(
        'خطأ',
        'بيانات الأدمن غير متوفرة',
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    }
    if (cur.isEmpty) {
      Get.snackbar(
        'خطأ',
        'ادخل كلمة السر الحالية للتحقق',
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    }

    try {
      saving(true);

      // نرسل: id, current_password, new_password
      final res = await _api.postForm(Env.adminChangePassword, {
        'id': '${adm.id}',
        'current_password': cur,
        'new_password': np,
      });

      if (res is Map && (res['status'] == 'success' || res['ok'] == true)) {
        Get.snackbar(
          'تم',
          'تم تغيير كلمة السر بنجاح',
          snackPosition: SnackPosition.BOTTOM,
        );
        // نظف الحقول
        curPassCtrl.clear();
        newPassCtrl.clear();
        confirmPassCtrl.clear();
        return true;
      } else {
        final msg = (res is Map)
            ? (res['message'] ?? res['error'] ?? res.toString())
            : res.toString();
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
    } finally {
      saving(false);
    }
  }
}
