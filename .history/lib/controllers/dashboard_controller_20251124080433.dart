import 'dart:async';
import 'package:get/get.dart';
import 'package:iforenta_admin_2/data/models/dashboard_stats.dart';
import '../core/services/api_service.dart';
import '../core/config/env.dart';

class DashboardController extends GetxController {
  final _api = ApiService();

  // 0=يوم, 1=أسبوع, 2=شهر, 3=الكل
  final period = 3.obs;

  final Rxn<DashboardStats> stats = Rxn<DashboardStats>();
  final loadingStats = false.obs;

  // (الترتيب, الاسم, العدد, التاريخ, الصورة)
  RxList<(int, String, String, String, String)> mostOrdered =
      <(int, String, String, String, String)>[].obs;

  RxList<(String, String, String)> reviews = <(String, String, String)>[].obs;

  Timer? _autoRefreshTimer;

  @override
  void onInit() {
    super.onInit();
    refreshAll();
    _autoRefreshTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      refreshAll();
    });
    ever<int>(period, (_) => fetchMostOrdered());
  }

  @override
  void onClose() {
    _autoRefreshTimer?.cancel();
    super.onClose();
  }

  Future<void> refreshAll() async {
    await Future.wait([fetchStats(), fetchMostOrdered(), fetchReviews()]);
  }

  Future<void> fetchStats() async {
    try {
      loadingStats(true);
      final data = await _api.get(Env.stats);
      stats.value = DashboardStats.fromJson(
        data is Map ? Map<String, dynamic>.from(data) : {},
      );
    } finally {
      loadingStats(false);
    }
  }

  String _periodParam(int v) {
    switch (v) {
      case 0:
        return 'day';
      case 1:
        return 'week';
      case 2:
        return 'month';
      case 3:
      default:
        return 'all';
    }
  }

  /// ✅ يقرأ most_ordered.php مع دعم period
  Future<void> fetchMostOrdered() async {
    try {
      final per = _periodParam(period.value);
      final data = await _api.get(
        Env.mostOrdered,
        query: {
          'limit': '10',
          'period': per,
          // 'include_inactive': '1', // إذا حابب تُظهر غير المفعّل
        },
      );

      final list = (data is List)
          ? data.map((e) => Map<String, dynamic>.from(e)).toList()
          : <Map<String, dynamic>>[];

      final out = <(int, String, String, String, String)>[];

      for (var i = 0; i < list.length; i++) {
        final m = list[i];
        final rank = i + 1;
        final name = (m['name'] ?? '').toString();

        // نأخذ العدد ضمن الفترة أولاً، وإلا التراكمي كبديل
        final countNum = (m['order_count_period'] is num)
            ? (m['order_count_period'] as num).toInt()
            : (int.tryParse(
                    '${m['order_count_period'] ?? m['order_count'] ?? 0}',
                  ) ??
                  0);
        final countStr = '$countNum';

        // التاريخ: آخر طلب ضمن الفترة وإلا updated/created
        final date =
            (m['last_order_at'] ??
                    m['updated_at'] ??
                    m['item_updated_at'] ??
                    m['created_at'] ??
                    m['item_created_at'] ??
                    '')
                .toString();

        // الصورة
        final image = (m['image_url'] ?? m['image'] ?? '').toString();

        out.add((rank, name, countStr, date, image));
      }

      mostOrdered.assignAll(out);
    } catch (_) {
      // تجاهل الخطأ حتى لا تتعطّل الواجهة
    }
  }

  Future<void> fetchReviews() async {
    try {
      final data = await _api.get(Env.reviews);
      reviews.assignAll(
        (data as List).map(
          (e) => (
            (e['name'] ?? '').toString(),
            (e['time'] ?? '').toString(),
            (e['text'] ?? '').toString(),
          ),
        ),
      );
    } catch (_) {}
  }
}
