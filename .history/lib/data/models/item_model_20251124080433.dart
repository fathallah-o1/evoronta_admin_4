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
    // مرونة مفاتيح الصورة
    final img = (j['image_url'] ?? j['imageUrl'] ?? j['image'] ?? '')
        .toString();

    return ItemModel(
      id: int.tryParse('${j['id']}') ?? 0,
      name: (j['name'] ?? '').toString(),
      description: (j['description'] ?? '').toString(),
      price: double.tryParse('${j['price']}') ?? 0.0,
      discount: (j['discount'] == null || '${j['discount']}'.isEmpty)
          ? null
          : '${j['discount']}',
      imageUrl: img,
      categoryId: int.tryParse('${j['category_id'] ?? j['categoryId']}') ?? 0,
      rating: double.tryParse('${j['rating'] ?? 0}') ?? 0,
      orderCount: int.tryParse('${j['order_count'] ?? 0}') ?? 0,

      // الحقول الإضافية
      isActive: ['1', 1, true, 'true'].contains(j['is_active']),
      dailyQuota: j['daily_quota'] == null
          ? null
          : int.tryParse('${j['daily_quota']}'),
      quotaDate: j['quota_date']?.toString(),
      quotaUsed: int.tryParse('${j['quota_used'] ?? 0}') ?? 0,
      remaining: j['remaining'] == null
          ? null
          : int.tryParse('${j['remaining']}'),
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
