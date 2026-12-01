/// Customer-visible product saved inside the authenticated customer's Wishlist.
class WishlistProductItem {
  final String id;
  final String name;
  final String slug;
  final String brand;
  final String imageUrl;
  final double price;
  final double mrp;
  final int discountPercent;
  final String unit;
  final int availableStock;
  final bool inStock;
  final bool isAsap60;
  final int moq;
  final int? maxOrderQuantity;
  final bool hasMultipleVariants;
  final String? defaultVariantId;
  final String vendorId;
  final String vendorName;
  final double? rating;

  const WishlistProductItem({
    required this.id,
    required this.name,
    required this.slug,
    this.brand = '',
    this.imageUrl = '',
    required this.price,
    this.mrp = 0,
    this.discountPercent = 0,
    this.unit = 'unit',
    this.availableStock = 0,
    this.inStock = true,
    this.isAsap60 = false,
    this.moq = 1,
    this.maxOrderQuantity,
    this.hasMultipleVariants = false,
    this.defaultVariantId,
    this.vendorId = 'vnd-apex-01',
    this.vendorName = 'Buildora Verified Supplier',
    this.rating,
  });

  bool get hasValidDiscount =>
      discountPercent > 0 && mrp > price && price > 0;
}
