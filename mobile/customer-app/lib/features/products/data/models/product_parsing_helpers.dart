import '../../domain/entities/product_entities.dart';

/// Shared JSON extraction helpers reused by Home, Search/Catalog, and Product models
/// to guarantee identical card & PDP parsing rules without duplicated logic.
class ProductJsonParsingHelpers {
  ProductJsonParsingHelpers._();

  static List<String> extractImageUrls(Map<String, dynamic> json) {
    final urls = <String>[];
    final seen = <String>{};

    void addUrl(String? raw) {
      final clean = (raw ?? '').trim();
      if (clean.isNotEmpty && seen.add(clean)) {
        urls.add(clean);
      }
    }

    final images = json['images'];
    if (images is List) {
      for (final item in images) {
        if (item is String) {
          addUrl(item);
        } else if (item is Map) {
          addUrl((item['url'] ?? item['imageUrl'] ?? '').toString());
        }
      }
    }

    final imageItems = json['imageItems'];
    if (imageItems is List) {
      for (final item in imageItems) {
        if (item is Map) {
          addUrl((item['url'] ?? item['imageUrl'] ?? '').toString());
        }
      }
    }

    addUrl((json['image'] ?? json['imageUrl'])?.toString());
    return urls;
  }

  static List<BulkPricingTier> extractBulkPricing(
    Map<String, dynamic> json, {
    double fallbackUnitPrice = 0,
  }) {
    final raw = json['bulkPricing'];
    if (raw is! List) return const <BulkPricingTier>[];
    final tiers = <BulkPricingTier>[];
    for (final entry in raw) {
      if (entry is! Map) continue;
      final minQty = _toInt(entry['minQuantity'] ?? entry['minQty']);
      final pct = _toDouble(entry['discountPercentage']);
      var unitPrice = _toDouble(entry['unitPrice'] ?? entry['price']);
      if (unitPrice <= 0 && fallbackUnitPrice > 0 && pct > 0) {
        unitPrice =
            double.parse((fallbackUnitPrice * (1 - pct / 100)).toStringAsFixed(2));
      }
      if (minQty >= 2 && unitPrice > 0) {
        tiers.add(
          BulkPricingTier(
            minQuantity: minQty,
            discountPercentage: pct,
            unitPrice: unitPrice,
          ),
        );
      }
    }
    tiers.sort((a, b) => a.minQuantity.compareTo(b.minQuantity));
    return tiers;
  }

  static String extractSpecSubtitle(Map<String, dynamic> json) {
    final specs = json['specifications'];
    const preferredKeys = [
      'Grade',
      'Tile Dimensions',
      'Thickness',
      'Standard',
      'Dimensions',
      'Size',
    ];
    if (specs is Map) {
      for (final k in preferredKeys) {
        final v = specs[k]?.toString().trim();
        if (v != null && v.isNotEmpty) return v;
      }
    } else if (specs is List) {
      for (final k in preferredKeys) {
        for (final row in specs) {
          if (row is Map &&
              (row['label'] ?? row['key'] ?? '')
                      .toString()
                      .trim()
                      .toLowerCase() ==
                  k.toLowerCase()) {
            final v = (row['value'] ?? '').toString().trim();
            if (v.isNotEmpty) return v;
          }
        }
      }
    }
    return '';
  }

  static bool areAllVariantsOutOfStock(dynamic rawVariants) {
    if (rawVariants is! List || rawVariants.isEmpty) return false;
    var hasAnyVariant = false;
    for (final v in rawVariants) {
      if (v is! Map) continue;
      hasAnyVariant = true;
      final available = v['isAvailable'] != false;
      final inStock = v['inStock'] != false;
      final statusActive =
          (v['status'] ?? 'ACTIVE').toString().toUpperCase() != 'INACTIVE';
      final stock = v['stock'] is num
          ? (v['stock'] as num).toInt()
          : (v['stockCount'] is num ? (v['stockCount'] as num).toInt() : null);
      final hasStock = stock == null || stock > 0;
      if (available && inStock && statusActive && hasStock) {
        return false;
      }
    }
    return hasAnyVariant;
  }

  static List<String> extractDeliverySpeeds(Map<String, dynamic> json) {
    final raw = json['deliverySpeedAvailable'];
    if (raw is! List) return const <String>[];
    return raw
        .map((e) => e.toString().trim().toUpperCase())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  static int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim()) ?? 0;
    return 0;
  }

  static double _toDouble(dynamic value) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim()) ?? 0;
    return 0;
  }
}
