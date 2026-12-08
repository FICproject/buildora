import '../../domain/entities/product_entities.dart';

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

List<String> _toStringList(dynamic raw) {
  if (raw is! List) return const [];
  return raw
      .map((e) => e?.toString().trim() ?? '')
      .where((e) => e.isNotEmpty)
      .toList(growable: false);
}

const Map<String, String> _policyLabels = {
  'RETURN_AND_EXCHANGE': 'Return & Exchange Available',
  'RETURN_ONLY': 'Return Only',
  'EXCHANGE_ONLY': 'Exchange Only',
  'NO_RETURN_NO_EXCHANGE': 'No Return / No Exchange',
};

final RegExp _multiDimRegex = RegExp(r'\d\s*[x×*]\s*\d', caseSensitive: false);
final RegExp _massRegex = RegExp(
  r'(?:^|\b)(\d+(?:\.\d+)?)\s*(kilograms?|kgs?|grams?|gms?|gm|g|tonnes?|tons?|mt)\b',
  caseSensitive: false,
);
final RegExp _volRegex = RegExp(
  r'(?:^|\b)(\d+(?:\.\d+)?)\s*(litres?|liters?|ltrs?|ltr|ml|l)\b',
  caseSensitive: false,
);
final RegExp _countRegex = RegExp(
  r'(?:^|\b)(\d+(?:\.\d+)?)\s*(tiles?|pcs?|pieces?|sheets?|rolls?|units?)\b',
  caseSensitive: false,
);
final RegExp _genericPackRegex =
    RegExp(r'^(standard|1 unit|unit)$', caseSensitive: false);

({String dimension, double value})? _parsePackagingMeasure(dynamic raw) {
  final str = raw?.toString().trim() ?? '';
  if (str.isEmpty || _multiDimRegex.hasMatch(str)) return null;

  final massMatch = _massRegex.firstMatch(str);
  if (massMatch != null) {
    final qty = double.tryParse(massMatch.group(1) ?? '');
    if (qty == null || !qty.isFinite || qty <= 0) return null;
    final unitToken = (massMatch.group(2) ?? '').toLowerCase();
    final factor = unitToken.startsWith('g')
        ? 0.001
        : (unitToken.startsWith('t') || unitToken == 'mt')
            ? 1000.0
            : 1.0;
    return (dimension: 'mass', value: qty * factor);
  }

  final volMatch = _volRegex.firstMatch(str);
  if (volMatch != null) {
    final qty = double.tryParse(volMatch.group(1) ?? '');
    if (qty == null || !qty.isFinite || qty <= 0) return null;
    final unitToken = (volMatch.group(2) ?? '').toLowerCase();
    final factor = unitToken == 'ml' ? 0.001 : 1.0;
    return (dimension: 'volume', value: qty * factor);
  }

  final countMatch = _countRegex.firstMatch(str);
  if (countMatch != null) {
    final qty = double.tryParse(countMatch.group(1) ?? '');
    if (qty == null || !qty.isFinite || qty <= 0) return null;
    return (dimension: 'count', value: qty);
  }

  return null;
}

bool _hasPackagingMeasureConflict(dynamic a, dynamic b) {
  final mA = _parsePackagingMeasure(a);
  final mB = _parsePackagingMeasure(b);
  if (mA == null || mB == null) return false;
  if (mA.dimension != mB.dimension) return false;
  return (mA.value - mB.value).abs() > 1e-6;
}

String? _findMapKeyIgnoreCase(Map<String, dynamic> map, String target) {
  final lower = target.toLowerCase();
  for (final k in map.keys) {
    if (k.trim().toLowerCase() == lower) return k;
  }
  return null;
}

/// Sanitizes untrusted HTML fragments from backend descriptions safely without script execution.
class ProductHtmlSanitizer {
  ProductHtmlSanitizer._();

  static final RegExp _dangerousBlockRegex = RegExp(
    r'<(script|style|iframe|object|embed|svg|math|form|input|button|textarea|select|meta|link)\b[^>]*>[\s\S]*?</\1>',
    caseSensitive: false,
  );
  static final RegExp _dangerousSelfRegex = RegExp(
    r'<(script|style|iframe|object|embed|svg|math|form|input|button|textarea|select|meta|link)\b[^>]*\/?>',
    caseSensitive: false,
  );
  static final RegExp _tagRegex = RegExp(r'</?([a-zA-Z0-9]+)(?:\s+[^>]*)?>');
  static final RegExp _jsUriRegex =
      RegExp(r'javascript\s*:', caseSensitive: false);

  static const Set<String> _allowedTags = {
    'p',
    'br',
    'b',
    'strong',
    'i',
    'em',
    'u',
    'h2',
    'h3',
    'h4',
    'ul',
    'ol',
    'li',
  };

  static String sanitize(String rawHtml) {
    final trimmed = rawHtml.trim();
    if (trimmed.isEmpty) return '';
    var cleaned = trimmed
        .replaceAll(_dangerousBlockRegex, '')
        .replaceAll(_dangerousSelfRegex, '');

    cleaned = cleaned.replaceAllMapped(_tagRegex, (m) {
      final tag = (m.group(1) ?? '').toLowerCase();
      if (!_allowedTags.contains(tag)) return '';
      if (tag == 'br') return '<br />';
      final full = m.group(0) ?? '';
      return full.startsWith('</') ? '</$tag>' : '<$tag>';
    });

    return cleaned.replaceAll(_jsUriRegex, '').trim();
  }
}

class ProductDetailModel {
  ProductDetailModel._();

  static ProductDetail? tryFromJson(
    Map<String, dynamic> json, {
    DateTime? fetchedAt,
  }) {
    if (json['isActive'] == false || json['isSuspended'] == true) return null;
    final approval =
        (json['approvalStatus'] ?? 'APPROVED').toString().toUpperCase();
    if (approval != 'APPROVED') return null;

    final id = (json['id'] ?? json['_id'] ?? '').toString().trim();
    final name = (json['name'] ?? '').toString().trim();
    final slug = (json['slug'] ?? id).toString().trim();
    if (id.isEmpty || name.isEmpty) return null;

    // 1. Ordered Image Gallery respecting primaryImageId & saved imageItems order
    final orderedUrls = <String>[];
    final seenUrls = <String>{};
    void addUrl(String raw) {
      final u = raw.trim();
      if (u.isNotEmpty && seenUrls.add(u)) {
        orderedUrls.add(u);
      }
    }

    final primaryImageId = json['primaryImageId']?.toString().trim();
    final rawImageItems = json['imageItems'];
    if (rawImageItems is List && rawImageItems.isNotEmpty) {
      final itemMaps = rawImageItems.whereType<Map<String, dynamic>>().toList();
      final primaryItem = itemMaps.where(
        (m) =>
            (primaryImageId != null && m['id']?.toString() == primaryImageId) ||
            m['isPrimary'] == true,
      );
      for (final item in primaryItem) {
        addUrl((item['url'] ?? item['imageUrl'] ?? '').toString());
      }
      for (final item in itemMaps) {
        addUrl((item['url'] ?? item['imageUrl'] ?? '').toString());
      }
    }
    if (json['images'] is List) {
      for (final raw in json['images'] as List) {
        if (raw is String) addUrl(raw);
        if (raw is Map)
          addUrl((raw['url'] ?? raw['imageUrl'] ?? '').toString());
      }
    }
    addUrl((json['image'] ?? json['imageUrl'] ?? '').toString());

    // 2. Pricing, MRP, Discount & GST
    final price = _toDouble(json['price']);
    final mrp = _toDouble(json['mrp']);
    final discount = mrp > price && mrp > 0
        ? (((mrp - price) / mrp) * 100).round()
        : _toInt(json['discount']);
    final rawGst = json['gstRate'] != null
        ? _toDouble(json['gstRate'], fallback: -1)
        : -1.0;
    final gstRate = rawGst >= 0 ? rawGst : null;

    final totalStock = _toInt(json['stockCount'] ?? json['stock'], fallback: 0);
    final reserved = _toInt(json['reservedStock'], fallback: 0);
    final availableStock = json['availableStock'] != null
        ? _toInt(json['availableStock'], fallback: 0).clamp(0, 999999)
        : (totalStock - reserved).clamp(0, 999999);
    final inStock = (json['inStock'] as bool?) ?? (availableStock > 0);

    final rawRating = _toDouble(json['rating'], fallback: 0);
    final rating = rawRating > 0 ? rawRating : null;

    final brand = (json['brand'] ?? '').toString().trim();
    final brandSlug = (json['brandSlug'] ?? '').toString().trim();
    final childName =
        (json['childCategoryName'] ?? json['category'] ?? '').toString().trim();
    final childSlug = (json['childCategorySlug'] ?? json['categorySlug'] ?? '')
        .toString()
        .trim();
    final productTypeName =
        (json['productTypeName'] ?? json['subcategory'] ?? '')
            .toString()
            .trim();
    final productTypeSlug =
        (json['productTypeSlug'] ?? json['subcategorySlug'] ?? '')
            .toString()
            .trim();
    final rawPackSize = (json['packSize'] ?? '').toString().trim();
    final rawUnit = (json['unit'] ?? '').toString().trim();
    final sku = (json['sku'] ?? '').toString().trim();

    final rawSpecsMap = json['specifications'] is Map
        ? Map<String, dynamic>.from(json['specifications'] as Map)
        : <String, dynamic>{};
    final rawCatAttrsMap = json['categoryAttributes'] is Map
        ? Map<String, dynamic>.from(json['categoryAttributes'] as Map)
        : <String, dynamic>{};

    final rawAttrPack = rawCatAttrsMap['packSize'] is List
        ? ((rawCatAttrsMap['packSize'] as List).isNotEmpty
            ? (rawCatAttrsMap['packSize'] as List).first
            : '')
        : (rawCatAttrsMap['packSize'] ?? rawCatAttrsMap['packVolume'] ?? '');
    final attrPackSize = rawAttrPack.toString().trim();
    final packSizeSpecKey = _findMapKeyIgnoreCase(rawSpecsMap, 'Pack Size');
    final packagingSpecKey = _findMapKeyIgnoreCase(rawSpecsMap, 'Packaging');
    final sizeSpecKey = _findMapKeyIgnoreCase(rawSpecsMap, 'Size');

    final isGenericPack =
        rawPackSize.isEmpty || _genericPackRegex.hasMatch(rawPackSize);
    final canonicalPackSize = attrPackSize.isNotEmpty
        ? attrPackSize
        : (!isGenericPack
            ? rawPackSize
            : (packSizeSpecKey != null &&
                    (rawSpecsMap[packSizeSpecKey]?.toString().trim() ?? '')
                        .isNotEmpty
                ? rawSpecsMap[packSizeSpecKey].toString().trim()
                : (packagingSpecKey != null &&
                        (rawSpecsMap[packagingSpecKey]?.toString().trim() ?? '')
                            .isNotEmpty
                    ? rawSpecsMap[packagingSpecKey].toString().trim()
                    : rawUnit)));

    var unit = rawUnit;
    var packSize = canonicalPackSize;
    if (canonicalPackSize.isNotEmpty) {
      if (unit.isEmpty || _hasPackagingMeasureConflict(canonicalPackSize, unit)) {
        unit = canonicalPackSize;
      }
      if (packSizeSpecKey != null) {
        final existing = rawSpecsMap[packSizeSpecKey]?.toString().trim() ?? '';
        if (existing.isEmpty ||
            _hasPackagingMeasureConflict(canonicalPackSize, existing) ||
            attrPackSize.isNotEmpty) {
          rawSpecsMap[packSizeSpecKey] = canonicalPackSize;
        }
      } else if (attrPackSize.isNotEmpty) {
        rawSpecsMap['Pack Size'] = canonicalPackSize;
      }
      if (packagingSpecKey != null) {
        final existingPkg =
            rawSpecsMap[packagingSpecKey]?.toString().trim() ?? '';
        if (existingPkg.isEmpty ||
            _hasPackagingMeasureConflict(canonicalPackSize, existingPkg)) {
          rawSpecsMap[packagingSpecKey] = canonicalPackSize;
        }
      }
      final hasExplicitCategorySize = rawCatAttrsMap['size'] != null &&
              rawCatAttrsMap['size'].toString().trim().isNotEmpty ||
          rawCatAttrsMap['sizeOrLength'] != null &&
              rawCatAttrsMap['sizeOrLength'].toString().trim().isNotEmpty ||
          rawCatAttrsMap['sheetSize'] != null &&
              rawCatAttrsMap['sheetSize'].toString().trim().isNotEmpty ||
          rawSpecsMap['Sheet Size (Length x Width)'] != null;
      if (!hasExplicitCategorySize && sizeSpecKey != null) {
        final existingSz = rawSpecsMap[sizeSpecKey]?.toString().trim() ?? '';
        if (existingSz.isEmpty ||
            _hasPackagingMeasureConflict(canonicalPackSize, existingSz)) {
          rawSpecsMap[sizeSpecKey] = canonicalPackSize;
        }
      }
    }

    // 3. Attributes & Variants
    final attributes = <ProductAttributeGroup>[];
    if (json['attributes'] is List) {
      for (final rawAttr in json['attributes'] as List) {
        if (rawAttr is! Map<String, dynamic>) continue;
        final attrName = (rawAttr['name'] ?? '').toString().trim();
        if (attrName.isEmpty) continue;
        final opts = <ProductAttributeOption>[];
        if (rawAttr['options'] is List) {
          for (final rawOpt in rawAttr['options'] as List) {
            if (rawOpt is String && rawOpt.trim().isNotEmpty) {
              opts.add(ProductAttributeOption(
                  value: rawOpt.trim(), label: rawOpt.trim()));
            } else if (rawOpt is Map<String, dynamic>) {
              final val =
                  (rawOpt['value'] ?? rawOpt['label'] ?? '').toString().trim();
              final lbl = (rawOpt['label'] ?? val).toString().trim();
              if (val.isNotEmpty) {
                opts.add(ProductAttributeOption(
                  value: val,
                  label: lbl,
                  colorHex: rawOpt['colorHex']?.toString(),
                ));
              }
            }
          }
        }
        if (opts.isNotEmpty) {
          attributes.add(ProductAttributeGroup(
            id: (rawAttr['id'] ?? attrName).toString(),
            name: attrName,
            uiType: (rawAttr['uiType'] ?? 'cards').toString().trim(),
            options: opts,
            required: rawAttr['required'] as bool? ?? false,
          ));
        }
      }
    }

    final variants = <ProductVariantItem>[];
    if (json['variants'] is List) {
      for (final rawVar in json['variants'] as List) {
        if (rawVar is! Map<String, dynamic>) continue;
        final vId = (rawVar['id'] ?? '').toString().trim();
        final vName = (rawVar['name'] ?? '').toString().trim();
        if (vId.isEmpty || vName.isEmpty) continue;

        final vAttrs = <String, String>{};
        if (rawVar['attributes'] is Map) {
          (rawVar['attributes'] as Map).forEach((k, v) {
            if (k != null && v != null && v.toString().trim().isNotEmpty) {
              vAttrs[k.toString().trim()] = v.toString().trim();
            }
          });
        }

        variants.add(ProductVariantItem(
          id: vId,
          sku: (rawVar['sku'] ?? '').toString().trim(),
          name: vName,
          unit: (rawVar['unit'] ?? rawVar['packSize'] ?? '').toString().trim(),
          attributes: vAttrs,
          price: _toDouble(rawVar['price'], fallback: price),
          mrp: _toDouble(rawVar['mrp'], fallback: mrp),
          stock: rawVar['stock'] != null ? _toInt(rawVar['stock']) : null,
          inStock: rawVar['inStock'] as bool? ?? true,
          isAvailable: rawVar['isAvailable'] as bool? ?? true,
          status: (rawVar['status'] ?? 'ACTIVE').toString().trim(),
          imageUrl:
              (rawVar['image'] ?? rawVar['imageUrl'] ?? '').toString().trim(),
          moq: _toInt(rawVar['moq'], fallback: 1).clamp(1, 9999),
          rewardPointsPerUnit: rawVar['rewardPointsPerUnit'] != null ||
                  rawVar['rewardPoints'] != null
              ? _toInt(rawVar['rewardPointsPerUnit'] ?? rawVar['rewardPoints'])
                  .clamp(0, 100000)
              : null,
        ));
      }
    }

    // 3b. Dynamic attribute synthesis & option enrichment from multi-variant matrix
    if (variants.isNotEmpty) {
      String inferUiType(String key, int optionCount) {
        final lower = key.toLowerCase();
        if (lower.contains('color') ||
            lower.contains('colour') ||
            lower.contains('shade')) {
          return 'color_swatches';
        }
        if (optionCount > 6) return 'dropdown';
        if (lower.contains('pack') ||
            lower.contains('size') ||
            lower.contains('volume') ||
            lower.contains('weight') ||
            lower.contains('length') ||
            lower.contains('diameter') ||
            lower.contains('dimension')) {
          return 'cards';
        }
        return 'pills';
      }

      // Collect attribute keys and ordered unique option values from variants
      final variantAttrKeys = <String>[];
      final variantAttrValues = <String, List<String>>{};
      for (final v in variants) {
        v.attributes.forEach((k, val) {
          final cleanKey = k.trim();
          final cleanVal = val.trim();
          if (cleanKey.isEmpty || cleanVal.isEmpty) return;
          if (!variantAttrValues.containsKey(cleanKey)) {
            variantAttrKeys.add(cleanKey);
            variantAttrValues[cleanKey] = <String>[];
          }
          final existingVals = variantAttrValues[cleanKey]!;
          if (!existingVals
              .any((e) => e.toLowerCase() == cleanVal.toLowerCase())) {
            existingVals.add(cleanVal);
          }
        });
      }

      // Supplement any explicit attribute groups with options discovered in variants
      for (var i = 0; i < attributes.length; i++) {
        final grp = attributes[i];
        final matchedKey = variantAttrKeys.firstWhere(
          (k) => k.toLowerCase() == grp.name.toLowerCase(),
          orElse: () => '',
        );
        if (matchedKey.isEmpty) continue;
        final mergedOpts = List<ProductAttributeOption>.from(grp.options);
        for (final val in variantAttrValues[matchedKey]!) {
          if (!mergedOpts
              .any((o) => o.value.toLowerCase() == val.toLowerCase())) {
            mergedOpts.add(ProductAttributeOption(value: val, label: val));
          }
        }
        if (mergedOpts.length != grp.options.length) {
          attributes[i] = ProductAttributeGroup(
            id: grp.id,
            name: grp.name,
            uiType: grp.uiType,
            options: mergedOpts,
            required: grp.required,
          );
        }
      }

      // Synthesize missing attribute groups when variants > 1 expose unrendered keys
      if (variants.length > 1) {
        for (final key in variantAttrKeys) {
          final alreadyPresent = attributes
              .any((a) => a.name.toLowerCase() == key.toLowerCase());
          if (alreadyPresent) continue;
          final vals = variantAttrValues[key] ?? const [];
          if (vals.length <= 1 && attributes.isNotEmpty) continue;
          if (vals.isEmpty) continue;
          final safeId = key
              .toLowerCase()
              .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
              .replaceAll(RegExp(r'^-|-$'), '');
          attributes.add(
            ProductAttributeGroup(
              id: 'attr-${safeId.isEmpty ? 'opt' : safeId}',
              name: key,
              uiType: inferUiType(key, vals.length),
              options: vals
                  .map((v) => ProductAttributeOption(value: v, label: v))
                  .toList(growable: false),
              required: true,
            ),
          );
        }
      }
    }

    // 4. Deduplicated Specifications Table
    final specs = <ProductSpecEntry>[];
    final seenSpecKeys = <String>{};
    void addSpec(String label, String value) {
      final cleanLabel = label.trim();
      final cleanVal = value.trim();
      if (cleanLabel.isEmpty || cleanVal.isEmpty) return;
      final normalizedKey =
          cleanLabel.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
      if (seenSpecKeys.add(normalizedKey)) {
        specs.add(ProductSpecEntry(label: cleanLabel, value: cleanVal));
      }
    }

    if (brand.isNotEmpty) addSpec('Brand', brand);
    if (productTypeName.isNotEmpty || childName.isNotEmpty) {
      addSpec(
        'Product Type',
        productTypeName.isNotEmpty &&
                childName.isNotEmpty &&
                productTypeName.toLowerCase() != childName.toLowerCase()
            ? '$childName • $productTypeName'
            : (productTypeName.isNotEmpty ? productTypeName : childName),
      );
    }
    if (packSize.isNotEmpty || unit.isNotEmpty) {
      addSpec('Size / Pack Size', packSize.isNotEmpty ? packSize : unit);
    }
    if (sku.isNotEmpty) addSpec('SKU / Item Code', sku);
    if (json['warranty'] != null)
      addSpec('Warranty', json['warranty'].toString());
    if (json['certifications'] is List) {
      final certs = _toStringList(json['certifications']);
      if (certs.isNotEmpty)
        addSpec('Certifications & Standards', certs.join(', '));
    }
    if (rawSpecsMap.isNotEmpty) {
      rawSpecsMap.forEach((k, v) {
        if (v != null) addSpec(k.toString(), v.toString());
      });
    }
    if (rawCatAttrsMap.isNotEmpty) {
      rawCatAttrsMap.forEach((k, v) {
        if (v == null) return;
        String display = '';
        if (v is List) {
          display = v
              .where((e) => e != null && e.toString().trim().isNotEmpty)
              .join(', ');
        } else if (v is bool) {
          display = v ? 'Yes' : '';
        } else {
          display = v.toString().trim();
        }
        if (display.isEmpty) return;
        final formatted = k
            .toString()
            .replaceAllMapped(RegExp(r'([A-Z])'), (m) => ' ${m.group(1)}')
            .trim();
        final titled = formatted.isEmpty
            ? ''
            : formatted[0].toUpperCase() + formatted.substring(1);
        addSpec(titled, display);
      });
    }

    // 5. FAQs
    final faqs = <ProductFaqItem>[];
    if (json['faqs'] is List) {
      var idx = 0;
      for (final rawFaq in json['faqs'] as List) {
        if (rawFaq is! Map<String, dynamic>) continue;
        final q = (rawFaq['question'] ?? '').toString().trim();
        final a = (rawFaq['answer'] ?? '').toString().trim();
        if (q.isNotEmpty && a.isNotEmpty) {
          faqs.add(ProductFaqItem(
            id: (rawFaq['id'] ?? 'faq_$idx').toString(),
            question: q,
            answer: a,
          ));
          idx++;
        }
      }
    }

    // 6. Return & Exchange Policy
    ProductReturnPolicyInfo? parsedPolicy;
    final rawPolicy = json['returnExchangePolicy'];
    if (rawPolicy is Map<String, dynamic>) {
      final pType =
          (rawPolicy['policyType'] ?? 'RETURN_AND_EXCHANGE').toString().trim();
      parsedPolicy = ProductReturnPolicyInfo(
        policyType: pType,
        policyLabel: _policyLabels[pType] ?? pType,
        returnWindowDays: (rawPolicy['returnWindowDays'] as num?)?.toInt(),
        exchangeWindowDays: (rawPolicy['exchangeWindowDays'] as num?)?.toInt(),
        returnEligibilityConditions:
            (rawPolicy['returnEligibilityConditions'] ?? '').toString().trim(),
        exchangeEligibilityConditions:
            (rawPolicy['exchangeEligibilityConditions'] ?? '')
                .toString()
                .trim(),
        acceptedReasons: _toStringList(rawPolicy['acceptedReasons']),
        productConditionRequirements:
            (rawPolicy['productConditionRequirements'] ?? '').toString().trim(),
        packagingRequirements:
            (rawPolicy['packagingRequirements'] ?? '').toString().trim(),
        additionalInstructions:
            (rawPolicy['additionalInstructions'] ?? '').toString().trim(),
        platformMandatoryNote: (rawPolicy['platformMandatoryNote'] ?? '')
                .toString()
                .trim()
                .isNotEmpty
            ? rawPolicy['platformMandatoryNote'].toString().trim()
            : ProductReturnPolicyInfo.defaultPlatformMandatoryNote,
      );
    }

    // 7. Bulk Pricing
    final bulkTiers = <BulkPricingTier>[];
    if (json['bulkPricing'] is List) {
      for (final tier in json['bulkPricing'] as List) {
        if (tier is! Map<String, dynamic>) continue;
        final minQty = _toInt(tier['minQuantity'], fallback: 0);
        final disc = _toDouble(tier['discountPercentage'], fallback: 0);
        final unitPrice = _toDouble(tier['unitPrice'], fallback: 0);
        if (minQty > 0 && unitPrice > 0) {
          bulkTiers.add(BulkPricingTier(
            minQuantity: minQty,
            discountPercentage: disc,
            unitPrice: unitPrice,
          ));
        }
      }
    }

    // 8. Delivery Info & Restrictions (strictly backend-provided, never invented)
    ProductDeliveryMeta? deliveryInfo;
    final rawDelivery = json['deliveryInfo'];
    final deliveryMap = rawDelivery is Map
        ? Map<String, dynamic>.from(rawDelivery)
        : <String, dynamic>{};
    final hasAnyDeliveryField = deliveryMap.isNotEmpty ||
        json.containsKey('freeDeliveryThreshold') ||
        json.containsKey('deliveryCharge') ||
        json.containsKey('isFreeDeliveryEligible') ||
        json.containsKey('deliveryRestrictions');
    if (hasAnyDeliveryField) {
      double? parseNullableNum(dynamic v) {
        if (v is num) return v.toDouble();
        if (v is String && v.trim().isNotEmpty) {
          return double.tryParse(v.trim());
        }
        return null;
      }

      final rawWh =
          (deliveryMap['assignedWarehouse'] ?? json['assignedWarehouse'] ?? '')
              .toString()
              .trim();
      final rawWhId =
          (deliveryMap['warehouseId'] ?? json['warehouseId'] ?? '')
              .toString()
              .trim();
      final rawWhCity =
          (deliveryMap['warehouseCity'] ?? json['warehouseCity'] ?? '')
              .toString()
              .trim();
      final rawEtaText =
          (deliveryMap['etaText'] ?? json['etaText'] ?? '').toString().trim();
      final rawMsg =
          (deliveryMap['deliveryMessage'] ?? json['deliveryMessage'] ?? '')
              .toString()
              .trim();
      deliveryInfo = ProductDeliveryMeta(
        freeDeliveryThreshold: parseNullableNum(
          deliveryMap['freeDeliveryThreshold'] ?? json['freeDeliveryThreshold'],
        ),
        productFreeDeliveryThreshold: parseNullableNum(
          deliveryMap['productFreeDeliveryThreshold'] ??
              json['productFreeDeliveryThreshold'],
        ),
        deliveryCharge: parseNullableNum(
          deliveryMap['deliveryCharge'] ?? json['deliveryCharge'],
        ),
        isFreeDeliveryEligible: (deliveryMap['isFreeDeliveryEligible'] ??
                json['isFreeDeliveryEligible']) !=
            false,
        deliveryRestrictions: _toStringList(
          deliveryMap['deliveryRestrictions'] ?? json['deliveryRestrictions'],
        ),
        codEnabled: deliveryMap['codEnabled'] is bool
            ? deliveryMap['codEnabled'] as bool
            : (json['codEnabled'] is bool ? json['codEnabled'] as bool : null),
        codMaxOrderValue: parseNullableNum(
          deliveryMap['codMaxOrderValue'] ?? json['codMaxOrderValue'],
        ),
        assignedWarehouse: rawWh.isNotEmpty ? rawWh : null,
        warehouseId: rawWhId.isNotEmpty ? rawWhId : null,
        warehouseCity: rawWhCity.isNotEmpty ? rawWhCity : null,
        isServiceable: deliveryMap['isServiceable'] is bool
            ? deliveryMap['isServiceable'] as bool
            : null,
        etaMinutes: deliveryMap['etaMinutes'] is num
            ? (deliveryMap['etaMinutes'] as num).toInt()
            : null,
        etaText: rawEtaText.isNotEmpty ? rawEtaText : null,
        deliveryMessage: rawMsg.isNotEmpty ? rawMsg : null,
      );
    }

    return ProductDetail(
      id: id,
      slug: slug,
      sku: sku,
      name: name,
      brand: brand,
      brandSlug: brandSlug,
      mainCategoryId: (json['mainCategoryId'] ?? '').toString().trim(),
      mainCategorySlug: (json['mainCategorySlug'] ?? '').toString().trim(),
      mainCategoryName: (json['mainCategoryName'] ?? '').toString().trim(),
      childCategoryId: (json['childCategoryId'] ?? json['categoryId'] ?? '')
          .toString()
          .trim(),
      childCategorySlug: childSlug,
      childCategoryName: childName,
      productTypeId: (json['productTypeId'] ?? json['subcategoryId'] ?? '')
          .toString()
          .trim(),
      productTypeSlug: productTypeSlug,
      productTypeName: productTypeName,
      imageUrls: orderedUrls,
      price: price,
      mrp: mrp,
      discount: discount,
      gstRate: gstRate,
      moq: _toInt(json['moq'], fallback: 1).clamp(1, 9999),
      rewardPointsPerUnit: _toInt(
        json['rewardPointsPerUnit'] ?? json['rewardPoints'],
      ).clamp(0, 100000),
      unit: unit,
      packSize: packSize,
      availableStock: availableStock,
      inStock: inStock,
      rating: rating,
      reviewCount: _toInt(json['reviewCount'], fallback: 0),
      deliverySpeedAvailable: _toStringList(json['deliverySpeedAvailable']),
      shortDescription: (json['shortDescription'] ?? '').toString().trim(),
      description: (json['description'] ?? '').toString().trim(),
      descriptionHtml: ProductHtmlSanitizer.sanitize(
        (json['descriptionHtml'] ?? '').toString(),
      ),
      highlights: _toStringList(json['highlights']),
      applications: _toStringList(json['applications']),
      installationTips: _toStringList(json['installationTips']),
      safetyInstructions: _toStringList(json['safetyInstructions']),
      specifications: specs,
      faqs: faqs,
      returnExchangePolicy: parsedPolicy,
      returnPolicyText: (json['returnPolicy'] ?? '').toString().trim(),
      vendorId: (json['vendorId'] ?? '').toString().trim(),
      vendorName: (json['vendorName'] ?? '').toString().trim(),
      vendorCity: (json['vendorCity'] ?? '').toString().trim(),
      vendorVerified: json['vendorVerified'] as bool? ?? false,
      attributes: attributes,
      variants: variants,
      bulkPricing: bulkTiers,
      deliveryInfo: deliveryInfo,
      fetchedAt: fetchedAt ?? DateTime.now(),
    );
  }
}
