import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../controllers/drivers_controller.dart';
import '../../data/models/driver_model.dart';

class DriversView extends GetView<DriversController> {
  const DriversView({super.key});

  static const brown = Color(0xFF6F3F17);

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: brown,
          title: const Text('السائقين'),
          centerTitle: true,
        ),
        body: Obx(() {
          final List<DriverModel> list = controller.filtered;

          if (controller.loading.value && list.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          if (list.isEmpty) {
            return RefreshIndicator(
              onRefresh: controller.fetchDrivers,
              child: ListView(
                children: const [
                  SizedBox(height: 120),
                  Center(child: Text('لا يوجد سائقون')),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: controller.fetchDrivers,
            child: ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: list.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final d = list[i];
                return _DriverTile(
                  d,
                  onDelete: () => controller.deleteDriver(d),
                );
              },
            ),
          );
        }),

        // زر إضافة سائق جديد (يبقى كما هو)
        floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
        floatingActionButton: Padding(
          padding: const EdgeInsets.only(right: 16, bottom: 16),
          child: FloatingActionButton(
            backgroundColor: brown,
            onPressed: () => _showAddSheet(context),
            child: const Icon(Icons.add, color: Colors.white),
          ),
        ),
      ),
    );
  }

  void _showAddSheet(BuildContext context) {
    controller.resetForm();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) {
        final inset = MediaQuery.of(context).viewInsets.bottom;
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: EdgeInsets.only(bottom: inset),
            child: DraggableScrollableSheet(
              initialChildSize: 0.6,
              maxChildSize: 0.9,
              minChildSize: 0.4,
              builder: (_, __) => _AddDriverSheet(
                onSubmit: () async {
                  final ok = await controller.addDriver();
                  if (ok) Get.back();
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

/* -------- كرت السائق (بنفس تصميم المستخدم تقريباً) -------- */

class _DriverTile extends StatelessWidget {
  const _DriverTile(this.d, {this.onDelete});

  final DriverModel d;
  final VoidCallback? onDelete;

  static const brown = Color(0xFF6F3F17);

  @override
  Widget build(BuildContext context) {
    final String initial = d.name.trim().isNotEmpty
        ? d.name.trim().characters.first
        : 'س';

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        // فتح تفاصيل السائق وتمرير البيانات الأساسية
        Get.toNamed(
          '/drivers/details',
          parameters: {'id': d.id.toString(), 'name': d.name, 'phone': d.phone},
        );
      },
      // حذف عن طريق الضغط المطوّل (مع الحفاظ على التصميم النظيف)
      onLongPress: onDelete,
      child: Container(
        decoration: BoxDecoration(
          color: brown,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(.08), blurRadius: 8),
          ],
        ),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 8,
          ),
          leading: const Icon(Icons.chevron_left, color: Colors.white),
          trailing: CircleAvatar(
            radius: 22,
            backgroundColor: Colors.white,
            child: Text(
              initial,
              style: const TextStyle(color: brown, fontWeight: FontWeight.w800),
            ),
          ),
          title: Text(
            d.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          subtitle: Text(
            d.phone,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white70),
          ),
        ),
      ),
    );
  }
}

/* -------- BottomSheet (إضافة سائق) -------- */

class _AddDriverSheet extends StatelessWidget {
  const _AddDriverSheet({required this.onSubmit});
  final VoidCallback onSubmit;

  static const brown = Color(0xFF6F3F17);

  @override
  Widget build(BuildContext context) {
    final c = Get.find<DriversController>();
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 16,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        children: [
          const SizedBox(height: 8),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: brown,
              borderRadius: BorderRadius.circular(16),
            ),
            alignment: Alignment.center,
            child: const Text(
              'إضافة سائق جديد',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 16,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                children: [
                  _field(c.nameCtrl, 'اسم السائق'),
                  const SizedBox(height: 12),
                  _field(c.phoneCtrl, 'الهاتف', keyboard: TextInputType.phone),
                  const SizedBox(height: 12),
                  _field(c.passCtrl, 'الرقم السري', obscure: true),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: brown,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: onSubmit,
                      child: Obx(
                        () => c.saving.value
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text(
                                'حفظ',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _decor(String hint) => InputDecoration(
    hintText: hint,
    filled: true,
    fillColor: const Color(0xFFF2EFEA),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    border: OutlineInputBorder(
      borderSide: BorderSide.none,
      borderRadius: BorderRadius.circular(14),
    ),
  );

  Widget _field(
    TextEditingController c,
    String hint, {
    bool obscure = false,
    TextInputType keyboard = TextInputType.text,
  }) {
    return TextField(
      controller: c,
      obscureText: obscure,
      keyboardType: keyboard,
      decoration: _decor(hint),
    );
  }
}
