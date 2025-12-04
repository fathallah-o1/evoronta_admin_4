// lib/controllers/most_ordered_controller.dart
import 'dart:convert';
import 'package:get/get.dart';

import '../core/services/api_service.dart';
import '../core/config/env.dart';

/// ينتج نفس النوع الذي تتوقعه MostOrderedList:
/// (rank, name, count, date, imageUrl)
typedef MostOrderedRecord = (int, String, String, String, String);

class MostOrderedController extends GetxController {
  final _api = ApiService();

  /// 0: شهر, 1: أسبوع, 2: يوم, 3: الكل
  final period = 3.obs;

  /// العناصر المعروضة في الواجهة
  final items = <MostOrderedRecord>[].obs;

  /// حالة التحميل
  final loading = false.obs;

  /// لو حاب ترجع حتى الأصناف غير المفعّلة
  bool includeInactive = false;

  /// حد العناصر حسب الفترة (اختياري — لأن الـ API لا يدعم فلاتر زمنية)
  int _limitFor(int p) {
    switch (p) {
      case 0: // شهر
        return 20;
      case 1: // أسبوع
        return 15;
      case 2: // يوم
        return 10;
      default: // الكل
        return 50;
    }
  }

  /// استدعِ هذا عند تغيير التبويب
  Future<void> changePeriod(int p) async {
    if (p == period.value) return;
    period.value = p;
    await fetch();
  }

  @override
  void onReady() {
    super.onReady();
    fetch(); // أول تحميل
  }

  Future<void> fetch() async {
    final limit = _limitFor(period.value);
    try {
      loading(true);

      // نحاول استخدام Env.mostOrdered إن كان معرّف، وإلا نسقط إلى المسار الافتراضي
      final endpoint = (Env.mostOrdered.isNotEmpty)
          ? Env.mostOrdered
          : '${Env.base}/most_ordered.php';

      final res = await _api.get(
        endpoint,
        query: {
          'limit': '$limit',
          'include_inactive': includeInactive ? '1' : '0',
          't': DateTime.now().millisecondsSinceEpoch.toString(),
        },
      );

      final dynamic json = (res is String) ? jsonDecode(res) : res;

      // الـ PHP يرجّع مصفوفة عناصر مباشرة
      final List dataList = (json is List)
          ? json
          : (json is Map && json['data'] is List
                ? json['data']
                : const <dynamic>[]);

      final out = <MostOrderedRecord>[];

      for (var i = 0; i < dataList.length; i++) {
        final Map<String, dynamic> row = Map<String, dynamic>.from(
          dataList[i] as Map,
        );

        final rank = i + 1;
        final String name = (row['name'] ?? '').toString().trim();
        final int countInt = int.tryParse('${row['order_count'] ?? 0}') ?? 0;
        final String count = '$countInt'; // كـ نص
        final String date = (row['updated_at'] ?? row['created_at'] ?? '')
            .toString();
        final String image = (row['image_url'] ?? '').toString();

        out.add((rank, name, count, date, image));
      }

      items.assignAll(out);
    } catch (e) {
      // ترك القائمة كما هي في حال الفشل
      Get.log('most_ordered fetch error: $e');
    } finally {
      loading(false);
    }
  }
}
