class StaffModel {
  final int id;
  final String name;
  final String phone;
  final String role;
  final String avatarUrl;
  final bool isActive;

  StaffModel({
    required this.id,
    required this.name,
    required this.phone,
    required this.role,
    this.avatarUrl = '',
    this.isActive = true,
  });

  factory StaffModel.fromJson(Map<String, dynamic> j) => StaffModel(
    id: int.tryParse('${j['id']}') ?? 0,
    name: (j['name'] ?? '').toString(),
    phone: (j['phone'] ?? '').toString(),
    role: (j['role'] ?? 'admin').toString(),
    avatarUrl: (j['avatar_url'] ?? j['avatarUrl'] ?? '').toString(),
    isActive: ['1', 1, true, 'true'].contains(j['is_active']),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'role': role,
    'avatar_url': avatarUrl,
    'is_active': isActive ? 1 : 0,
  };

  StaffModel copyWith({
    int? id,
    String? name,
    String? phone,
    String? role,
    String? avatarUrl,
    bool? isActive,
  }) {
    return StaffModel(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      isActive: isActive ?? this.isActive,
    );
  }

  /// --- الجديد: محول من AdminUser (لو مختلف عن StaffModel) ---
  static StaffModel fromAdminUser(dynamic adminUser) {
    // نتوقع خصائص شائعة: id, name, phone, role, avatarUrl
    // عدّل الأسماء لو موديلك مختلف.
    return StaffModel(
      id: int.tryParse('${adminUser.id}') ?? 0,
      name: (adminUser.name ?? '').toString(),
      phone: (adminUser.phone ?? '').toString(),
      role: (adminUser.role ?? 'admin').toString(),
      avatarUrl: (adminUser.avatarUrl ?? '').toString(),
      isActive: true,
    );
  }
}
