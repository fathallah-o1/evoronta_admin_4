import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../core/services/api_service.dart';
import '../core/config/env.dart'; // مهم: لاستخدام مسارات Env

class SimpleRef {
  final int id;
  final String name;
  const SimpleRef(this.id, this.name);

  factory SimpleRef.fromJson(Map<String, dynamic> j) =>
      SimpleRef(
        int.tryParse('${j['id'] ?? 0}') ?? 0,
        (j['name'] ?? j['name_c'] ?? '').toString(),
      );
}

class ComponentRow {
  final int id;
  final String name;
  final RxBool selected;   // مفعّل للصنف؟
  final RxDouble price;    // سعر الإضافة (لـ additions فقط)

  ComponentRow({
    required this.id,
    required this.name,
    bool selected = false,
    double price = 0.0,
  })  : selected = RxBool(selected),
        price = RxDouble(price);
}

class ItemComponentsController extends GetxController {
  final _api = ApiService();

  // حالة عامّة
  final isBusy = false.obs;
  final isSaving = false.obs;

  // الأصناف
  final items = <SimpleRef>[].obs;
  final selectedItem = Rxn<SimpleRef>();

  // المكوّنات
  final additions = <ComponentRow>[].obs; // إضافات مدفوعة
  final removals  = <ComponentRow>[].obs; // مكوّنات قابلة للحذف

  // بحث
  final searchAdd = ''.obs;
  final searchRem = ''.obs;

  @override
  void onInit() {
    super.onInit();
    loadItemsAndComponents();
  }

  Future<void> loadItemsAndComponents() async {
    isBusy.value = true;
    try {
      // 1) الأصناف المختصرة للاختيار
      final rItems = await _api.get(Env.itemsSimpleList);
      if (rItems is Map && rItems['ok'] == true) {
        final list = (rItems['items'] as List? ?? const [])
            .map((e) => SimpleRef.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        items.assignAll(list);
      }

      // 2) جميع المكوّنات المتاحة
      final rComps = await _api.get(Env.componentsList);
      final base = <ComponentRow>[];
      if (rComps is Map && rComps['ok'] == true) {
        final comps = (rComps['components'] as List? ?? const []);
        for (final raw in comps) {
          final m = Map<String, dynamic>.from(raw as Map);
          final id = int.tryParse('${m['id'] ?? 0}') ?? 0;
          final name = (m['name'] ?? m['name_c'] ?? '').toString();
          final price = double.tryParse('${m['price'] ?? m['pri'] ?? 0}') ?? 0.0;
          base.add(ComponentRow(id: id, name: name, price: price));
        }
      }

      // ننسخ القائمة لقسمي الإضافة/الحذف
      additions.assignAll(
        base.map((e) => ComponentRow(
          id: e.id,
          name: e.name,
          selected: false,
          price: e.price.value, // double
        )),
      );

      removals.assignAll(
        base.map((e) => ComponentRow(
          id: e.id,
          name: e.name,
          selected: false,
          price: 0.0, // السعر غير مهم للمحذوفات
        )),
      );
    } catch (e) {
      if (kDebugMode) debugPrint('loadItemsAndComponents error: $e');
      Get.snackbar('خطأ', 'تعذّر تحميل البيانات');
    } finally {
      isBusy.value = false;
    }
  }

  /// عند تغيير الصنف: إعادة تحميل الربط الحالي له
  Future<void> loadItemBinding(SimpleRef item) async {
    selectedItem.value = item;

    // إعادة الضبط
    for (final a in additions) { a.selected.value = false; }
    for (final r in removals)  { r.selected.value = false; }

    if (item.id == 0) return;

    isBusy.value = true;
    try {
      Map<String, dynamic>? r;

      // نحاول GET مع query
      final g = await _api.get(
        Env.itemComponentsGet,
        query: {'item_id': '${item.id}'},
      );
      if (g is Map<String, dynamic>) r = g;

      // إن فشل GET نجرب POST فورم (توافقًا مع سيرفرات لا تدعم query)
      if (r == null || r['ok'] != true) {
        final p = await _api.post(
          Env.itemComponentsGet,
          body: {'item_id': '${item.id}'},
        );
        if (p is Map<String, dynamic>) r = p;
      }

      if (r != null && r['ok'] == true) {
        final adds = (r['additions'] as List? ?? const []);
        final rems = (r['removals']  as List? ?? const []);
        // عيّن الإضافات + السعر
        for (final a in additions) {
          Map<String, dynamic>? found;
          for (final raw in adds) {
            final m = Map<String, dynamic>.from(raw as Map);
            final id = int.tryParse('${m['id'] ?? 0}') ?? 0;
            if (id == a.id) { found = m; break; }
          }
          if (found != null) {
            a.selected.value = true;
            // pri أو price أو pri_override (لدعم سكربت قديم)
            final p = double.tryParse(
              '${found['price'] ?? found['pri'] ?? found['pri_override'] ?? a.price.value}',
            ) ?? a.price.value;
            a.price.value = p;
          }
        }

        // عيّن المحذوفات
        for (final rr in removals) {
          final exists = rems.any((raw) {
            final m = Map<String, dynamic>.from(raw as Map);
            final id = int.tryParse('${m['id'] ?? 0}') ?? 0;
            return id == rr.id;
          });
          rr.selected.value = exists;
        }
      }
    } catch (e) {
      if (kDebugMode) debugPrint('loadItemBinding error: $e');
      Get.snackbar('خطأ', 'تعذّر تحميل ربط هذا الصنف');
    } finally {
      isBusy.value = false;
    }
  }

  List<ComponentRow> get filteredAdditions {
    final q = searchAdd.value.trim();
    if (q.isEmpty) return additions;
    return additions.where((e) => e.name.contains(q)).toList();
  }

  List<ComponentRow> get filteredRemovals {
    final q = searchRem.value.trim();
    if (q.isEmpty) return removals;
    return removals.where((e) => e.name.contains(q)).toList();
  }

  /// حفظ ربط الصنف بالمكوّنات
  Future<void> save() async {
    final sel = selectedItem.value;
    if (sel == null) {
      Get.snackbar('تنبيه', 'اختر صنفًا أولاً');
      return;
    }
    isSaving.value = true;
    try {
      final adds = additions
          .where((e) => e.selected.value)
          .map((e) => {'id': e.id, 'price': e.price.value})
          .toList();

      final rems = removals
          .where((e) => e.selected.value)
          .map((e) => {'id': e.id})
          .toList();

      final res = await _api.post(
        Env.itemComponentsSave,
        body: {
          'item_id': '${sel.id}',
          'additions': jsonEncode(adds),
          'removals':  jsonEncode(rems),
        },
      );

      if (res is Map && res['ok'] == true) {
        Get.snackbar('تم', 'تم حفظ الربط بنجاح');
      } else {
        Get.snackbar('خطأ', (res is Map && res['message'] != null)
            ? '${res['message']}' : 'تعذّر الحفظ');
      }
    } catch (e) {
      if (kDebugMode) debugPrint('save error: $e');
      Get.snackbar('خطأ', 'فشل الاتصال بالسيرفر');
    } finally {
      isSaving.value = false;
    }
  }

  /// إضافة مكوّن جديد (زر "مكوّن جديد +")
  Future<bool> addNewComponent({
    required String name,
    required double price,
  }) async {
    try {
      final res = await _api.post(
        Env.componentAdd,
        body: {
          'name': name,
          'price': price.toString(), // كـ String متوافق مع POST form
        },
      );

      if (res is Map && res['ok'] == true) {
        final id = int.tryParse('${res['id'] ?? 0}') ?? 0;

        // أضفه محليًا للقائمتين
        final row = ComponentRow(id: id, name: name, price: price);
        additions.add(row);
        removals.add(ComponentRow(id: id, name: name, price: 0.0));
        return true;
      }

      // في حال رجع خطأ برسالة من السيرفر
      if (res is Map && res['message'] != null) {
        Get.snackbar('خطأ', '${res['message']}');
      }
      return false;
    } catch (e) {
      if (kDebugMode) debugPrint('addNewComponent error: $e');
      Get.snackbar('خطأ', 'تعذّرت إضافة المكوّن');
      return false;
    }
  }
}