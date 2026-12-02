import '../../domain/entities/wishlist_entities.dart';

double _toDouble(dynamic value, {double fallback = 0}) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim()) ?? fallback;
  return fallback;
}

int _toInt(dynamic value, {int fallback = 0}) {
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim()) ?? fallback;
  return fallback;
}

class WishlistProductModel {
  WishlistProductModel._();

  static WishlistProductItem? tryFromJson(Map<String, dynamic> json) {
    if (json['isActive'] == false || json['isSuspended'] == true) return null;
    final approval =
        (json['approvalStatus'] ?? 'APPROVED').toString().toUpperCase();
    if (approval != 'APPROVED') return null;

    final id = (json['id'] ?? json['productId'] ?? '').toString().trim();
    final name = (json['name'] ?? '').toString().trim();
    final slug = (json['slug'] ?? id).toString().trim();
    if (id.isEmpty || name.isEmpty) return null;

    final price = _toDouble(json['price']);
    final mrp = _toDouble(json['mrp'], fallback: price);
    final rawDiscount = _toInt(json['discount']);
    final discountPercent = rawDiscount > 0
        ? rawDiscount
        : (mrp > price && mrp > 0 ? (((mrp - price) / mrp) * 100).round() : 0);

    var imageUrl = (json['imageUrl'] ?? json['image'] ?? '').toString().trim();
    if (imageUrl.isEmpty && json['images'] is List) {
      final list = json['images'] as List;
      if (list.isNotEmpty) {
        final first = list.first;
        if (first is String) imageUrl = first.trim();
        if (first is Map) {
          imageUrl =
              (first['url'] ?? first['imageUrl'] ?? '').toString().trim();
        }
      }
    }

    final totalStock = _toInt(json['stockCount'] ?? json['stock']);
    final reserved = _toInt(json['reservedStock']);
    final availableStock = json['availableStock'] != null
        ? _toInt(json['availableStock']).clamp(0, 999999)
        : (totalStock - reserved).clamp(0, 999999);
    final inStock = (json['inStock'] as bool? ?? (availableStock > 0)) &&
        availableStock > 0;

    final speeds = json['deliverySpeedAvailable'];
    final isAsap60 = speeds is List &&
        speeds.any((e) => e.toString().toUpperCase() == 'ASAP_60');

    final variants =
        json['variants'] is List ? json['variants'] as List : const [];
    final hasMultipleVariants = variants.length > 1;
    final firstVariantId = variants.length == 1 && variants.first is Map
        ? (variants.first['id'] ?? '').toString().trim()
        : null;

    final rawRating = _toDouble(json['rating']);
    final rawMoq = _toInt(json['moq'], fallback: 1);
    final rawMaxOrder = _toInt(json['maxOrderQuantity'], fallback: 0);

    return WishlistProductItem(
      id: id,
      name: name,
      slug: slug,
      brand: (json['brand'] ?? '').toString().trim(),
      imageUrl: imageUrl,
      price: price,
      mrp: mrp,
      discountPercent: discountPercent,
      unit: (json['unit'] ?? json['packSize'] ?? 'unit').toString().trim(),
      availableStock: availableStock,
      inStock: inStock,
      isAsap60: isAsap60,
      moq: rawMoq < 1 ? 1 : rawMoq,
      maxOrderQuantity: rawMaxOrder > 0 ? rawMaxOrder : null,
      hasMultipleVariants: hasMultipleVariants,
      defaultVariantId: firstVariantId != null && firstVariantId.isNotEmpty
          ? firstVariantId
          : null,
      vendorId: (json['vendorId'] ?? 'vnd-apex-01').toString().trim(),
      vendorName: (json['vendorName'] ?? 'Buildora Verified Supplier')
          .toString()
          .trim(),
      rating: rawRating > 0 ? rawRating : null,
    );
  }

  static List<WishlistProductItem> parseList(dynamic raw) {
    if (raw is! List) return const [];
    final seen = <String>{};
    final result = <WishlistProductItem>[];
    for (final entry in raw) {
      if (entry is! Map<String, dynamic>) continue;
      final item = tryFromJson(entry);
      if (item == null || !seen.add(item.id)) continue;
      result.add(item);
    }
    return result;
  }
}
