class ItemModel {
  final int id;
  final String name;
  final String description;
  final double price;
  final String? discount;
  final String imageUrl;
  final int categoryId;
  final double rating;
  final int orderCount;

  // الحقول الإضافية للتحكم في تفعيل الصنف والكمية اليومية
  final bool isActive;
  final int? dailyQuota; // الحد اليومي (null = بدون حد)
  final String? quotaDate; // تاريخ آخر تحديث للكمية اليومية
  final int quotaUsed; // عدد الطلبات المستهلكة اليوم
  final int? remaining; // الكمية المتبقية (محسوبة من السيرفر)

  ItemModel({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.imageUrl,
    required this.categoryId,
    this.discount,
    this.rating = 0,
    this.orderCount = 0,
    this.isActive = true,
    this.dailyQuota,
    this.quotaDate,
    this.quotaUsed = 0,
    this.remaining,
  });

  factory ItemModel.fromJson(Map<String, dynamic> j) {
    int _toInt(dynamic v) {
      if (v == null) return 0;
      if (v is int) return v;
      if (v is double) return v.toInt();
      return int.tryParse('$v') ?? 0;
    }

    double _toDouble(dynamic v) {
      if (v == null) return 0.0;
      if (v is double) return v;
      if (v is int) return v.toDouble();
      return double.tryParse('$v') ?? 0.0;
    }

    int? _toNullableInt(dynamic v) {
      if (v == null) return null;
      final s = '$v'.trim();
      if (s.isEmpty || s.toLowerCase() == 'null') return null;
      return int.tryParse(s);
    }

    // مرونة مفاتيح الصورة
    final img =
        (j['image_url'] ?? j['imageUrl'] ?? j['image'] ?? '').toString();

    // خصم كنص (لو موجود وغير فارغ)
    String? _discount(dynamic v) {
      if (v == null) return null;
      final s = '$v'.trim();
      if (s.isEmpty || s.toLowerCase() == 'null') return null;
      return s;
    }

    return ItemModel(
      id: _toInt(j['id']),
      name: (j['name'] ?? '').toString(),
      description: (j['description'] ?? '').toString(),
      price: _toDouble(j['price']),
      discount: _discount(j['discount']),
      imageUrl: img,
      categoryId: _toInt(j['category_id'] ?? j['categoryId']),
      rating: _toDouble(j['rating'] ?? 0),
      orderCount: _toInt(j['order_count'] ?? 0),

      // الحقول الإضافية
      isActive: _toInt(j['is_active']) == 1,
      dailyQuota: _toNullableInt(j['daily_quota']),
      quotaDate: j['quota_date']?.toString(),
      quotaUsed: _toInt(j['quota_used'] ?? 0),
      remaining: _toNullableInt(j['remaining']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'price': price,
        'discount': discount,
        'image_url': imageUrl,
        'category_id': categoryId,
        'rating': rating,
        'order_count': orderCount,
        'is_active': isActive ? 1 : 0,
        'daily_quota': dailyQuota,
        'quota_date': quotaDate,
        'quota_used': quotaUsed,
        'remaining': remaining,
      };

  ItemModel copyWith({
    int? id,
    String? name,
    String? description,
    double? price,
    String? discount,
    String? imageUrl,
    int? categoryId,
    double? rating,
    int? orderCount,
    bool? isActive,
    int? dailyQuota,
    String? quotaDate,
    int? quotaUsed,
    int? remaining,
  }) {
    return ItemModel(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      price: price ?? this.price,
      discount: discount ?? this.discount,
      imageUrl: imageUrl ?? this.imageUrl,
      categoryId: categoryId ?? this.categoryId,
      rating: rating ?? this.rating,
      orderCount: orderCount ?? this.orderCount,
      isActive: isActive ?? this.isActive,
      dailyQuota: dailyQuota ?? this.dailyQuota,
      quotaDate: quotaDate ?? this.quotaDate,
      quotaUsed: quotaUsed ?? this.quotaUsed,
      remaining: remaining ?? this.remaining,
    );
  }
}
