import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iforenta_admin_2/controllers/AuthController.dart';
import '../../core/routes/app_routes.dart';

class LoginView extends StatefulWidget {
  const LoginView({super.key});
  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final _formKey = GlobalKey<FormState>();
  final phoneCtrl = TextEditingController();
  final passCtrl = TextEditingController();
  final auth = Get.find<AuthController>();

  bool _obscure = true;

  @override
  void dispose() {
    phoneCtrl.dispose();
    passCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const brown = Color(0xFF6F3F17);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF3F0ED),
        body: Stack(
          children: [
            // الهيدر العلوي البني مع إنحناءة
            Container(
              height: MediaQuery.of(context).size.height * 0.32,
              decoration: const BoxDecoration(
                color: brown,
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(32),
                ),
              ),
            ),

            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(height: 12),

                        // اللوجو الدائري
                        Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(.15),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.restaurant_menu_rounded,
                              color: brown,
                              size: 40,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // النص العلوي
                        const Text(
                          'لوحة تحكم إيفورونتا',
                          style: TextStyle(
                            color: Color.fromARGB(255, 0, 0, 0),
                            fontWeight: FontWeight.w900,
                            fontSize: 20,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'سجّل دخولك لإدارة الطلبات والمستخدمين',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color.fromARGB(255, 0, 0, 0),
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 20),

                        // كرت تسجيل الدخول
                        Card(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          elevation: 8,
                          shadowColor: Colors.black.withOpacity(.12),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
                            child: Form(
                              key: _formKey,
                              child: Obx(
                                () => Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    const Text(
                                      'تسجيل الدخول',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 18,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    const Text(
                                      'أدخل بيانات حساب الأدمن أو المستقبِل',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.black54,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const SizedBox(height: 18),

                                    // رقم الهاتف
                                    TextFormField(
                                      controller: phoneCtrl,
                                      keyboardType: TextInputType.phone,
                                      decoration: _dec(
                                        hint: 'رقم الهاتف',
                                        icon: Icons.phone_iphone_rounded,
                                      ),
                                      validator: (v) => v!.trim().isEmpty
                                          ? 'أدخل رقم الهاتف'
                                          : null,
                                    ),
                                    const SizedBox(height: 12),

                                    // كلمة المرور
                                    TextFormField(
                                      controller: passCtrl,
                                      obscureText: _obscure,
                                      decoration: _dec(
                                        hint: 'كلمة المرور',
                                        icon: Icons.lock_outline_rounded,
                                        suffix: IconButton(
                                          icon: Icon(
                                            _obscure
                                                ? Icons.visibility_off_rounded
                                                : Icons.visibility_rounded,
                                            color: Colors.black45,
                                          ),
                                          onPressed: () {
                                            setState(() {
                                              _obscure = !_obscure;
                                            });
                                          },
                                        ),
                                      ),
                                      validator: (v) => v!.isEmpty
                                          ? 'أدخل كلمة المرور'
                                          : null,
                                    ),
                                    const SizedBox(height: 18),

                                    // زر الدخول
                                    SizedBox(
                                      height: 48,
                                      child: ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: brown,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                          ),
                                        ),
                                        onPressed: auth.isBusy.value
                                            ? null
                                            : () async {
                                                if (!_formKey.currentState!
                                                    .validate()) {
                                                  return;
                                                }
                                                final ok = await auth.login(
                                                  phone: phoneCtrl.text.trim(),
                                                  password: passCtrl.text,
                                                );
                                                if (!ok) return;

                                                final role =
                                                    (auth.admin.value?.role ??
                                                            '')
                                                        .toLowerCase()
                                                        .trim();
                                                if (role == 'receiver') {
                                                  Get.offAllNamed(
                                                    Routes.receiverHome,
                                                  );
                                                } else {
                                                  Get.offAllNamed(
                                                    Routes.dashboard,
                                                  );
                                                }
                                              },
                                        child: auth.isBusy.value
                                            ? const SizedBox(
                                                width: 20,
                                                height: 20,
                                                child:
                                                    CircularProgressIndicator(
                                                      color: Colors.white,
                                                      strokeWidth: 2,
                                                    ),
                                              )
                                            : const Text(
                                                'دخول',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w900,
                                                  fontSize: 15,
                                                ),
                                              ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // ملاحظة صغيرة أسفل الكرت
                        const Text(
                          'هذا الدخول مخصّص لفريق المطعم فقط',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color.fromARGB(255, 0, 0, 0),
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _dec({
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, color: Colors.black54),
      suffixIcon: suffix,
      filled: true,
      fillColor: const Color(0xFFF2EFEA),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderSide: BorderSide.none,
        borderRadius: BorderRadius.circular(14),
      ),
    );
  }
}
