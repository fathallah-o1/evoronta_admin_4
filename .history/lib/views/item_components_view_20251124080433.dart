import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/item_components_controller.dart';

/// ألوان وخطوط
const _brand = Color.fromARGB(255, 112, 56, 30); // البرتقالي
const _bg = Color(0xFFF8F8FA);
const _cardB = Color(0xFFE9ECF1);
const _textD = Color(0xFF2B2F36);
const _textM = Color(0xFF60636B);
const _textL = Color(0xFF9AA0A6);

class ItemComponentsView extends StatelessWidget {
  const ItemComponentsView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.put(ItemComponentsController());
    final width = MediaQuery.of(context).size.width;
    final isPhone = width < 600;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _bg,
        appBar: AppBar(
          backgroundColor: const Color.fromARGB(255, 255, 255, 255),
          elevation: 0,
          centerTitle: true,
          title: const Text(
            'ربط المكوّنات بالصنف',
            style: TextStyle(color: _textD, fontWeight: FontWeight.w700),
          ),
          iconTheme: const IconThemeData(color: _textD),
        ),

        floatingActionButton: Obx(
          () => FloatingActionButton.extended(
            onPressed: c.isSaving.value ? null : c.save,
            backgroundColor: const Color.fromARGB(255, 112, 60, 36),
            foregroundColor: Colors.white,
            label: const Text('حفظ'),
            icon: const Icon(Icons.save_outlined),
          ),
        ),

        body: Obx(() {
          if (c.isBusy.value && c.items.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SectionHeader(
                    title: 'الصنف',
                    icon: Icons.inventory_2_outlined,
                  ),
                  const SizedBox(height: 10),

                  // Dropdown داخل بطاقة
                  _CardWrap(
                    child: DropdownButtonFormField<SimpleRef>(
                      isExpanded: true,
                      initialValue: c.selectedItem.value,
                      items: c.items
                          .map(
                            (e) => DropdownMenuItem(
                              value: e,
                              child: Text(
                                e.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) c.loadItemBinding(v);
                      },
                      decoration: const InputDecoration(
                        hintText: 'اختر صنفًا',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),

                  const SizedBox(height: 18),
                  _SectionHeader(
                    title: 'إدارة المكوّنات',
                    icon: Icons.tune_rounded,
                    trailing: _OutlinedIconButton(
                      icon: Icons.add_rounded,
                      label: 'مكوّن جديد',
                      onTap: () => _showAddComponentDialog(context, c),
                    ),
                  ),

                  const SizedBox(height: 10),

                  // شريط البحث
                  _CardWrap(
                    child: Row(
                      children: [
                        Expanded(
                          child: _SearchField(
                            hint: '...ابحث في الإضافات',
                            onChanged: (s) => c.searchAdd.value = s,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _SearchField(
                            hint: '...ابحث في المحذوفات',
                            onChanged: (s) => c.searchRem.value = s,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // القوائم: تبويب على الهاتف / عمودين على الشاشات الأوسع
                  if (isPhone)
                    DefaultTabController(
                      length: 2,
                      child: Column(
                        children: [
                          _TabsBar(
                            tabs: const [
                              Tab(text: 'مكوّنات إضافية (+)'),
                              Tab(text: 'مكوّنات تُحذف (-)'),
                            ],
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 560,
                            child: TabBarView(
                              physics: const BouncingScrollPhysics(),
                              children: [
                                _ComponentList(
                                  title: 'مكوّنات إضافية (+)',
                                  rows: c.filteredAdditions,
                                  showPrice: true,
                                ),
                                _ComponentList(
                                  title: 'مكوّنات تُحذف (-)',
                                  rows: c.filteredRemovals,
                                  showPrice: false,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: _ComponentList(
                            title: 'مكوّنات إضافية (+)',
                            rows: c.filteredAdditions,
                            showPrice: true,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _ComponentList(
                            title: 'مكوّنات تُحذف (-)',
                            rows: c.filteredRemovals,
                            showPrice: false,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  /// Dialog: إضافة مكوّن جديد (الاسم + السعر)
  static Future<void> _showAddComponentDialog(
    BuildContext context,
    ItemComponentsController c,
  ) async {
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController(text: '0');

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('إضافة مكوّن'),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'اسم المكوّن',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: priceCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'السعر الابتدائي',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color.fromARGB(255, 112, 57, 32),
            ),
            onPressed: () async {
              final name = nameCtrl.text.trim();
              final price = double.tryParse(priceCtrl.text.trim()) ?? 0.0;
              if (name.isEmpty) {
                Get.snackbar('تنبيه', 'أدخل اسم المكوّن');
                return;
              }
              final ok = await c.addNewComponent(name: name, price: price);
              if (ok) {
                Get.snackbar('تم', 'تمت إضافة المكوّن');
                Navigator.pop(context);
              } else {
                Get.snackbar('خطأ', 'تعذّرت الإضافة');
              }
            },
            icon: const Icon(Icons.check),
            label: const Text('حفظ'),
          ),
        ],
      ),
    );
  }
}

/* -------------------------- Widgets مساعدة -------------------------- */

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.icon,
    this.trailing,
  });

  final String title;
  final IconData icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: _textM),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            color: _textM,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        const Spacer(),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class _CardWrap extends StatelessWidget {
  const _CardWrap({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _cardB),
      ),
      child: child,
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.hint, required this.onChanged});
  final String hint;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) {
    return TextField(
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(Icons.search),
        isDense: true,
        border: const OutlineInputBorder(),
      ),
    );
  }
}

class _OutlinedIconButton extends StatelessWidget {
  const _OutlinedIconButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, color: const Color.fromARGB(255, 112, 61, 37)),
      label: Text(
        label,
        style: const TextStyle(color: Color.fromARGB(255, 112, 65, 43)),
      ),
      style: OutlinedButton.styleFrom(
        side: const BorderSide(color: Color.fromARGB(255, 112, 66, 45)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}

class _TabsBar extends StatelessWidget {
  const _TabsBar({required this.tabs});
  final List<Widget> tabs;
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _cardB),
      ),
      child: TabBar(
        labelColor: Colors.white,
        unselectedLabelColor: _textM,
        indicator: BoxDecoration(
          color: const Color.fromARGB(255, 112, 60, 36),
          borderRadius: BorderRadius.circular(12),
        ),
        tabs: tabs,
      ),
    );
  }
}

/* ===================== قائمة المكوّنات (بدون Overflow) ===================== */

class _ComponentList extends StatelessWidget {
  const _ComponentList({
    required this.title,
    required this.rows,
    required this.showPrice,
  });

  final String title;
  final List<ComponentRow> rows;
  final bool showPrice;

  static const _tileRadius = 14.0;
  static const _tilePad = EdgeInsets.symmetric(horizontal: 12, vertical: 10);

  @override
  Widget build(BuildContext context) {
    return _CardWrap(
      child: Column(
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: _textM,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: rows.isEmpty
                ? const Center(
                    child: Text(
                      'لا توجد بيانات',
                      style: TextStyle(color: _textL),
                    ),
                  )
                : ListView.separated(
                    physics: const BouncingScrollPhysics(),
                    itemCount: rows.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final row = rows[i];
                      return Obx(() {
                        final isOn = row.selected.value;
                        final price = row.price.value;
                        return InkWell(
                          borderRadius: BorderRadius.circular(_tileRadius + 4),
                          onTap: () => row.selected.value = !isOn,
                          child: Container(
                            padding: _tilePad,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(_tileRadius),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x11000000),
                                  blurRadius: 6,
                                  offset: Offset(0, 2),
                                ),
                              ],
                              border: Border.all(
                                color: isOn
                                    ? const Color(0xFFFFD9C8)
                                    : const Color(0xFFE7EAF0),
                              ),
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 28,
                                  child: Checkbox(
                                    value: isOn,
                                    onChanged: (v) =>
                                        row.selected.value = v ?? false,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    side: const BorderSide(
                                      color: Color(0xFFBDC3CA),
                                    ),
                                    activeColor: const Color.fromARGB(
                                      255,
                                      112,
                                      55,
                                      29,
                                    ),
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                ),
                                const SizedBox(width: 8),

                                // الاسم والسعر
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        row.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                          color: _textD,
                                        ),
                                      ),
                                      if (showPrice) ...[
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            Text(
                                              '${price % 1 == 0 ? price.toInt() : price} د.ل',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: isOn ? _textD : _textL,
                                              ),
                                            ),
                                            const Spacer(),
                                            if (isOn)
                                              IconButton(
                                                padding: EdgeInsets.zero,
                                                constraints:
                                                    const BoxConstraints(
                                                      minWidth: 32,
                                                      minHeight: 32,
                                                    ),
                                                iconSize: 18,
                                                onPressed: () =>
                                                    _editPrice(context, row),
                                                icon: const Icon(
                                                  Icons.edit_rounded,
                                                  color: _brand,
                                                ),
                                                tooltip: 'تعديل السعر',
                                              ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      });
                    },
                  ),
          ),
        ],
      ),
    );
  }

  /// BottomSheet لتعديل السعر (منع Overflow)
  static Future<void> _editPrice(BuildContext context, ComponentRow row) async {
    final controller = TextEditingController(
      text:
          (row.price.value % 1 == 0
                  ? row.price.value.toInt().toString()
                  : row.price.value.toString())
              .trim(),
    );

    await showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: 16 + MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 6),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFE0E4EA),
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
              const SizedBox(height: 18),
              const Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'تعديل سعر الإضافة',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textAlign: TextAlign.center,
                decoration: const InputDecoration(
                  hintText: '0',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _brand,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () {
                    final v = double.tryParse(controller.text.trim()) ?? 0.0;
                    row.price.value = v;
                    Navigator.pop(ctx);
                  },
                  icon: const Icon(Icons.check),
                  label: const Text('تأكيد'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
