// lib/controllers/receiver_items_controller.dart

import 'dart:convert';

import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/services/api_service.dart';
import '../core/config/env.dart';
import '../data/models/item_model.dart';

class ReceiverItemsController extends GetxController {
  final _api = ApiService();

  final loading = false.obs;
  final items = <ItemModel>[].obs;

  /// حالة زر "تشغيل/إيقاف جميع الأصناف"
  final bulkBusy = false.obs;

  /* ===================== كاش داخل الذاكرة ===================== */

  static List<ItemModel>? _itemsCache;
  static DateTime? _itemsCacheAt;
  static const Duration _itemsCacheTTL = Duration(seconds: 30);

  bool _isFresh(DateTime? t) {
    if (t == null) return false;
    return DateTime.now().difference(t) < _itemsCacheTTL;
  }

  /* ===================== كاش على الجهاز ===================== */

  static const String _itemsCacheKey = 'receiver_items_cache';
  static const String _itemsCacheAtKey = 'receiver_items_cache_at';

  Future<void> _saveItemsToLocal(List<ItemModel> list) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = list
          .map<Map<String, dynamic>>(_itemToMap)
          .map<String>(jsonEncode)
          .toList();
      await prefs.setStringList(_itemsCacheKey, encoded);
      await prefs.setString(
        _itemsCacheAtKey,
        DateTime.now().toIso8601String(),
      );
    } catch (_) {
      // نتجاهل أي خطأ في التخزين بدون كسر التطبيق
    }
  }

  Future<bool> loadItemsFromCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final listStr = prefs.getStringList(_itemsCacheKey);
      final atStr = prefs.getString(_itemsCacheAtKey);

      if (listStr == null || atStr == null) return false;

      final at = DateTime.tryParse(atStr);
      if (!_isFresh(at)) return false;

      final list = listStr
          .map((s) => jsonDecode(s))
          .map<ItemModel>(
            (j) => ItemModel.fromJson(
              Map<String, dynamic>.from(j as Map),
            ),
          )
          .toList();

      items.assignAll(list);

      _itemsCache = list;
      _itemsCacheAt = at;

      return true;
    } catch (_) {
      return false;
    }
  }

  void _refreshCacheFromCurrent() {
    final snapshot = items.toList();
    _itemsCache = snapshot;
    _itemsCacheAt = DateTime.now();
    _saveItemsToLocal(snapshot);
  }

  Map<String, dynamic> _itemToMap(ItemModel it) {
    // نجهّز JSON شبه الـ API علشان fromJson يشتغل كويس
    return <String, dynamic>{
      'id': it.id,
      'name': it.name,
      'description': it.description,
      'price': it.price,
      'image_url': it.imageUrl,
      'imageUrl': it.imageUrl,
      'is_active': it.isActive ? 1 : 0,
      'daily_quota': it.dailyQuota,
      'quota_used': it.quotaUsed,
      'remaining': it.remaining,
    };
  }

  /* ===================== دورة الحياة ===================== */

  @override
  void onInit() {
    super.onInit();
    // نحاول أولاً من الكاش، لو فشل → من السيرفر
    fetchItems();
  }

  /* ===================== جلب الأصناف ===================== */

  Future<void> fetchItems({bool force = false}) async {
    // 1) حاول من الكاش المحلّي (SharedPreferences)
    if (!force && await loadItemsFromCache()) {
      return;
    }

    // 2) حاول من كاش الذاكرة
    if (!force && _isFresh(_itemsCacheAt) && _itemsCache != null) {
      items.assignAll(_itemsCache!);
      return;
    }

    loading(true);
    try {
      final res = await _api.get(Env.receiverGetItems);
      final list = (res is Map && res['items'] is List)
          ? (res['items'] as List)
          : const [];

      final parsed = list
          .map(
            (e) => ItemModel.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          )
          .toList();

      items.assignAll(parsed);

      _refreshCacheFromCurrent();
    } finally {
      loading(false);
    }
  }

  /* ===================== تشغيل/إيقاف صنف ===================== */

  Future<void> toggleItem(ItemModel it, bool value) async {
    await _api.postForm(Env.receiverToggleItem, {
      'item_id': '${it.id}',
      'is_active': value ? '1' : '0',
    });

    final i = items.indexWhere((x) => x.id == it.id);
    if (i != -1) {
      items[i] = items[i].copyWith(isActive: value);
      _refreshCacheFromCurrent();
    }
  }

  /* ===================== تحديد الكمية اليومية ===================== */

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
      _refreshCacheFromCurrent();
    }
  }

  /* ===================== إغلاق جميع الأصناف ===================== */

  Future<void> closeAllItems() async {
    if (items.isEmpty) {
      Get.snackbar(
        'تنبيه',
        'لا توجد أصناف لإغلاقها',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    // لو في عملية شغالة (تحميل/إغلاق) ما نعيدش
    if (loading.value || bulkBusy.value) return;

    bulkBusy.value = true;
    try {
      final snapshot = items.toList();

      for (final it in snapshot) {
        if (it.isActive) {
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
      bulkBusy.value = false;
    }
  }
}
