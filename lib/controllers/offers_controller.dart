import 'dart:convert';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/services/api_service.dart';
import '../core/config/env.dart';
import '../data/models/offer_model.dart';

class OffersController extends GetxController {
  final _api = ApiService();

  // الحالة والبيانات
  final offers = <OfferModel>[].obs;
  final loading = false.obs;

  // ========= كاش داخل الذاكرة (Static Shared Cache) =========
  static List<OfferModel>? _cacheOffers;
  static DateTime? _cacheAt;
  static const Duration _cacheTtl = Duration(seconds: 20);

  // ========= كاش دائم SharedPreferences =========
  static const String _storageKey = 'cache_offers';
  static const String _storageTime = 'cache_offers_time';

  bool get _hasValidCache {
    if (_cacheOffers == null || _cacheAt == null) return false;
    final diff = DateTime.now().difference(_cacheAt!);
    return diff < _cacheTtl;
  }

  void _updateCacheFromList(List<OfferModel> list) async {
    _cacheOffers = List<OfferModel>.from(list);
    _cacheAt = DateTime.now();

    final prefs = await SharedPreferences.getInstance();
    prefs.setString(
      _storageKey,
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );
    prefs.setString(_storageTime, _cacheAt!.toIso8601String());
  }

  Future<void> _loadCacheFromStorage() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    final timeStr = prefs.getString(_storageTime);

    if (raw == null || timeStr == null) return;

    try {
      final t = DateTime.tryParse(timeStr);
      if (t == null) return;

      final diff = DateTime.now().difference(t);
      if (diff > _cacheTtl) return;

      final list = jsonDecode(raw) as List;
      final parsed = list
          .map((e) => OfferModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      _cacheOffers = parsed;
      _cacheAt = t;

      offers.assignAll(parsed);
    } catch (_) {}
  }

  @override
  void onInit() {
    super.onInit();
    _loadCacheFromStorage().then((_) {
      fetchOffers();
    });
  }

  /* =================== Utils =================== */

  Map<String, dynamic>? _safeDecode(dynamic res) {
    try {
      if (res == null) return null;

      if (res is Map<String, dynamic>) return res;
      if (res is Map) return Map<String, dynamic>.from(res);

      try {
        final dynamic body = (res as dynamic).body;
        if (body is String) res = body;
      } catch (_) {}

      String s = res.toString().trim();
      if (s.isNotEmpty && s.codeUnitAt(0) == 0xFEFF) {
        s = s.substring(1);
      }

      final i = s.indexOf('{');
      final j = s.lastIndexOf('}');
      if (i != -1 && j != -1) s = s.substring(i, j + 1);

      dynamic obj = jsonDecode(s);
      if (obj is String) obj = jsonDecode(obj);

      if (obj is Map<String, dynamic>) return obj;
      if (obj is Map) return Map<String, dynamic>.from(obj);
    } catch (_) {}

    return null;
  }

  bool _looksSuccess(dynamic raw) {
    final s = raw?.toString() ?? '';
    return s.contains('"status":"success"') ||
        s.contains('"ok":true') ||
        s.contains('"code":200');
  }

  /* =================== جلب العروض =================== */
  Future<void> fetchOffers({bool force = false}) async {
    try {
      if (!force && _hasValidCache) {
        offers.assignAll(_cacheOffers!);
        return;
      }

      loading(true);

      final data = await _api.get(
        Env.offersList,
        query: {'t': DateTime.now().millisecondsSinceEpoch.toString()},
      );

      List<OfferModel> list;
      if (data is List) {
        list = data
            .map(
              (e) => OfferModel.fromJson(
                Map<String, dynamic>.from(e as Map),
              ),
            )
            .toList();
      } else if (data is Map && data['data'] is List) {
        list = (data['data'] as List)
            .map(
              (e) => OfferModel.fromJson(
                Map<String, dynamic>.from(e as Map),
              ),
            )
            .toList();
      } else if (data is String) {
        final j = jsonDecode(data);
        if (j is List) {
          list = j
              .map(
                (e) => OfferModel.fromJson(
                  Map<String, dynamic>.from(e as Map),
                ),
              )
              .toList();
        } else if (j is Map && j['data'] is List) {
          list = (j['data'] as List)
              .map(
                (e) => OfferModel.fromJson(
                  Map<String, dynamic>.from(e as Map),
                ),
              )
              .toList();
        } else {
          list = <OfferModel>[];
        }
      } else {
        list = <OfferModel>[];
      }

      offers.assignAll(list);
      _updateCacheFromList(list);
    } catch (e) {
      offers.clear();
      Get.snackbar(
        'خطأ',
        'تعذر جلب العروض',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      loading(false);
    }
  }

  Future<void> refreshOffers() => fetchOffers(force: true);

  /* =================== إضافة/تعديل/حذف =================== */

  Future<void> addOffer({
    required String title,
    double? price,
    String? imagePath,
    String? imageUrl,
    String? description,
  }) async {
    try {
      dynamic res;
      if ((imagePath ?? '').isNotEmpty) {
        res = await _api.postMultipart(
          Env.offerAdd,
          fields: {
            'title': title,
            if (price != null) 'price': '$price',
            if ((description ?? '').isNotEmpty) 'description': description!,
          },
          filePath: imagePath!,
          fieldName: 'image',
        );
      } else {
        res = await _api.postForm(Env.offerAdd, {
          'title': title,
          if (price != null) 'price': '$price',
          if ((imageUrl ?? '').isNotEmpty) 'image_url': imageUrl!,
          if ((description ?? '').isNotEmpty) 'description': description!,
        });
      }

      final j = _safeDecode(res);
      if ((j != null && ((j['ok'] == true) || (j['status'] == 'success'))) ||
          (j == null && _looksSuccess(res))) {
        await fetchOffers(force: true);
        Get.back();
        return;
      }

      final msg = j?['message']?.toString() ?? 'تعذر إضافة العرض';
      Get.snackbar('خطأ', msg, snackPosition: SnackPosition.BOTTOM);
    } catch (e) {
      Get.snackbar(
        'خطأ',
        'تعذر إضافة العرض',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<void> updateOffer(OfferModel m, {String? imagePath}) async {
    try {
      dynamic res;
      if ((imagePath ?? '').isNotEmpty) {
        res = await _api.postMultipart(
          Env.offerUpdate,
          fields: {
            'id': '${m.id}',
            'title': m.title,
            if (m.price != null) 'price': '${m.price}',
          },
          filePath: imagePath!,
          fieldName: 'image',
        );
      } else {
        res = await _api.postForm(Env.offerUpdate, {
          'id': '${m.id}',
          'title': m.title,
          'image_url': m.imageUrl,
          if (m.price != null) 'price': '${m.price}',
        });
      }

      final j = _safeDecode(res);
      if ((j != null && ((j['ok'] == true) || (j['status'] == 'success'))) ||
          (j == null && _looksSuccess(res))) {
        await fetchOffers(force: true);
        Get.back();
      } else {
        final msg = j?['message']?.toString() ?? 'تعذر تعديل العرض';
        Get.snackbar('خطأ', msg, snackPosition: SnackPosition.BOTTOM);
      }
    } catch (e) {
      Get.snackbar(
        'خطأ',
        'تعذر تعديل العرض',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<void> deleteOffer(int id) async {
    try {
      final res = await _api.postForm(Env.offerDelete, {'id': '$id'});
      final j = _safeDecode(res);

      final ok =
          (j != null && ((j['ok'] == true) || (j['status'] == 'success'))) ||
              _looksSuccess(res);

      if (ok) {
        offers.removeWhere((o) => o.id == id);

        if (_cacheOffers != null) {
          _cacheOffers =
              _cacheOffers!.where((o) => o.id != id).toList(growable: false);
          _cacheAt = DateTime.now();
        }
      } else {
        final msg = j?['message']?.toString() ?? 'تعذر حذف العرض';
        Get.snackbar('خطأ', msg, snackPosition: SnackPosition.BOTTOM);
      }
    } catch (e) {
      Get.snackbar(
        'خطأ',
        'تعذر حذف العرض',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }
}
