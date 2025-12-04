import 'package:get/get.dart';
import '../core/services/api_service.dart';
import '../core/config/env.dart';
import '../data/models/item_model.dart';

class ReceiverItemsController extends GetxController {
  final _api = ApiService();

  final loading = false.obs;
  final items = <ItemModel>[].obs;

  @override
  void onInit() {
    super.onInit();
    fetchItems();
  }

  Future<void> fetchItems() async {
    loading(true);
    try {
      final res = await _api.get(Env.receiverGetItems);
      final list = (res is Map && res['items'] is List)
          ? (res['items'] as List)
          : const [];
      items.assignAll(
        list
            .map((e) => ItemModel.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
    } finally {
      loading(false);
    }
  }

  Future<void> toggleItem(ItemModel it, bool value) async {
    await _api.postForm(Env.receiverToggleItem, {
      'item_id': '${it.id}',
      'is_active': value ? '1' : '0',
    });
    final i = items.indexWhere((x) => x.id == it.id);
    if (i != -1) items[i] = items[i].copyWith(isActive: value);
  }

  Future<void> setDailyQuota(ItemModel it, int? quota) async {
    await _api.postForm(Env.receiverSetQuota, {
      'item_id': '${it.id}',
      'daily_quota': quota == null ? 'null' : '$quota',
    });
    final i = items.indexWhere((x) => x.id == it.id);
    if (i != -1) {
      items[i] = items[i].copyWith(
        dailyQuota: quota,
        quotaUsed: 0,
        remaining: quota,
        isActive: (quota == null) ? items[i].isActive : true,
      );
    }
  }

  Future<void> closeAllItems() async {
    if (items.isEmpty) {
      Get.snackbar(
        'تنبيه',
        'لا توجد أصناف لإغلاقها',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    // لو في عملية شغّالة، ما نعيدش
    if (loading.value) return;

    loading(true);
    try {
      // نعمل نسخة من القائمة عشان لو toggleItem عدّل القائمة ما يصيرش خطأ
      final currentItems = items.toList();

      for (final it in currentItems) {
        if (it.isActive) {
          // نفترض أن toggleItem ترسل الطلب للسيرفر وتحدّث الحالة
          await toggleItem(it, false);
        }
      }

      Get.snackbar(
        'تم',
        'تم إغلاق جميع الأصناف لليوم',
        snackPosition: SnackPosition.BOTTOM,
      );
    } catch (e) {
      Get.snackbar(
        'خطأ',
        'تعذّر إغلاق جميع الأصناف: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      loading(false);
    }
  }
}
