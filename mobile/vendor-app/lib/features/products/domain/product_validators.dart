import 'dart:math';
import 'dart:typed_data';

import '../../../core/constants/app_constants.dart';
import '../../kyc/domain/kyc_validators.dart';
import '../data/models/product_models.dart';

class ImageDimensions {
  const ImageDimensions({
    required this.width,
    required this.height,
  });

  final int width;
  final int height;
}

/// Exact Dart parity validators mirroring `packages/validation/src/index.ts`
/// and `VendorProductsPage.tsx`.
abstract final class ProductValidators {
  static const int minProductImages = 3;
  static const int maxProductImages = 8;
  static const int maxImageSizeBytes = AppConstants.maxUploadFileSizeBytes;
  static const int minImageDimension = 200;
  static const int maxImageDimension = 6000;

  static const int maxProductHighlights = 15;
  static const int maxHighlightLength = 160;
  static const int maxDescriptionPlainChars = 5000;
  static const int maxProductFaqs = 20;
  static const int maxFaqQuestionLength = 200;
  static const int maxFaqAnswerLength = 1000;
  static const int minReturnWindowDays = 2;
  static const int maxReturnWindowDays = 30;

  static const String mandatoryProtectionNote =
      'Mandatory platform floor: Customers may always report wrong, damaged, defective, or missing items within 48 hours of delivery regardless of seller return policy.';

  static final RegExp _placeholderUrlRegex = RegExp(
    r'via\.placeholder|placeholder\.com|data:image\/svg',
    caseSensitive: false,
  );
  static final RegExp _hsnRegex = RegExp(r'^[0-9]{4,8}$');

  static String generateAutoSku() {
    final random = Random();
    final digits = 1000 + random.nextInt(9000);
    return 'SKU-BLR-$digits';
  }

  static String? validateProductName(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return 'Product name is required.';
    if (trimmed.length < 2) {
      return 'Product name must be at least 2 characters.';
    }
    if (trimmed.length > 180) {
      return 'Product name must be 180 characters or fewer.';
    }
    return null;
  }

  static String? validateSku(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return 'SKU is required.';
    if (trimmed.length < 2) return 'SKU must be at least 2 characters.';
    if (trimmed.length > 64) return 'SKU must be 64 characters or fewer.';
    return null;
  }

  static String? validateBrand(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return 'Brand name is required.';
    return null;
  }

  static String? validateHsnCode(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return null;
    if (!_hsnRegex.hasMatch(trimmed)) {
      return 'HSN code must be 4 to 8 numeric digits.';
    }
    return null;
  }

  static String? validatePriceAndMrp({
    required double? price,
    required double? mrp,
  }) {
    if (price == null || price <= 0) {
      return 'Selling price must be greater than ₹0.';
    }
    if (mrp == null || mrp <= 0) {
      return 'MRP must be greater than ₹0.';
    }
    if (price > mrp) {
      return 'Selling price cannot exceed MRP.';
    }
    return null;
  }

  static String? validateStockAndMoq({
    required int? stockCount,
    required int? moq,
  }) {
    if (stockCount == null || stockCount < 0) {
      return 'Stock quantity cannot be negative.';
    }
    if (moq == null || moq < 1) {
      return 'Minimum order quantity (MOQ) must be at least 1.';
    }
    return null;
  }

  static const int maxRewardPointsPerUnit = 100000;

  /// Validates Reward Points Per Unit: blank defaults to 0; rejects negatives,
  /// decimals, non-digits, or values above [maxRewardPointsPerUnit].
  static String? validateRewardPointsPerUnit(String rawText) {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) return null;
    if (!RegExp(r'^\d+$').hasMatch(trimmed)) {
      return 'Reward Points Per Unit must be a whole number (0 or greater).';
    }
    final parsed = int.tryParse(trimmed);
    if (parsed == null || parsed < 0 || parsed > maxRewardPointsPerUnit) {
      return 'Reward Points Per Unit must be between 0 and $maxRewardPointsPerUnit.';
    }
    return null;
  }

  static String stripHtmlToText(String html) {
    return html
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'</(p|li|div|h[1-6])>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll(RegExp(r'[ \t]+'), ' ')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }

  static String sanitizeDescriptionHtml(String input) {
    return input
        .replaceAll(
          RegExp(
              r'<\s*(script|style|iframe|object)[^>]*>[\s\S]*?<\s*/\s*\1\s*>',
              caseSensitive: false),
          '',
        )
        .replaceAll(
          RegExp(r'\s+on[a-z]+\s*=\s*"[^"]*"', caseSensitive: false),
          '',
        )
        .replaceAll(
          RegExp(r"\s+on[a-z]+\s*=\s*'[^']*'", caseSensitive: false),
          '',
        )
        .trim();
  }

  static bool isPlaceholderImageUrl(String url) =>
      _placeholderUrlRegex.hasMatch(url.trim());

  /// Pure-Dart port of `extractImageDimensionsFromBuffer` (`packages/validation/src/index.ts`)
  /// supporting PNG, WEBP (VP8, VP8L, VP8X), and JPEG SOF headers.
  static ImageDimensions? extractImageDimensionsFromBytes(Uint8List bytes) {
    if (bytes.length < 24) return null;

    // PNG: 89 50 4E 47 0D 0A 1A 0A, IHDR width/height at offsets 16..23
    if (bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      final bd = ByteData.sublistView(bytes);
      final w = bd.getUint32(16, Endian.big);
      final h = bd.getUint32(20, Endian.big);
      if (w > 0 && h > 0) return ImageDimensions(width: w, height: h);
      return null;
    }

    // WEBP: RIFF....WEBP
    if (bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      final chunk = String.fromCharCodes(bytes.sublist(12, 16));
      final bd = ByteData.sublistView(bytes);
      if (chunk == 'VP8X' && bytes.length >= 30) {
        final w = 1 + (bytes[24] | (bytes[25] << 8) | (bytes[26] << 16));
        final h = 1 + (bytes[27] | (bytes[28] << 8) | (bytes[29] << 16));
        return ImageDimensions(width: w, height: h);
      }
      if (chunk == 'VP8 ' && bytes.length >= 30) {
        final w = bd.getUint16(26, Endian.little) & 0x3FFF;
        final h = bd.getUint16(28, Endian.little) & 0x3FFF;
        if (w > 0 && h > 0) return ImageDimensions(width: w, height: h);
      }
      if (chunk == 'VP8L' && bytes.length >= 25) {
        final bits = bd.getUint32(21, Endian.little);
        final w = (bits & 0x3FFF) + 1;
        final h = ((bits >> 14) & 0x3FFF) + 1;
        return ImageDimensions(width: w, height: h);
      }
      return null;
    }

    // JPEG: FF D8
    if (bytes[0] == 0xFF && bytes[1] == 0xD8) {
      var offset = 2;
      while (offset + 4 <= bytes.length) {
        if (bytes[offset] != 0xFF) break;
        final marker = bytes[offset + 1];
        if (marker == 0xD9 || marker == 0xDA) break;
        final isSof = (marker >= 0xC0 && marker <= 0xC3) ||
            (marker >= 0xC5 && marker <= 0xC7) ||
            (marker >= 0xC9 && marker <= 0xCB) ||
            (marker >= 0xCD && marker <= 0xCF);
        if (isSof && offset + 9 <= bytes.length) {
          final bd = ByteData.sublistView(bytes);
          final h = bd.getUint16(offset + 5, Endian.big);
          final w = bd.getUint16(offset + 7, Endian.big);
          if (w > 0 && h > 0) return ImageDimensions(width: w, height: h);
          return null;
        }
        final segLen = (bytes[offset + 2] << 8) | bytes[offset + 3];
        if (segLen < 2) break;
        offset += 2 + segLen;
      }
    }
    return null;
  }

  /// Validates format signature, file size (<=5 MB), and image dimensions (200..6000px).
  static String? validateImageBytes({
    required Uint8List bytes,
    required String fileName,
  }) {
    if (bytes.isEmpty) {
      return '$fileName is empty.';
    }
    if (bytes.length > maxImageSizeBytes) {
      return '$fileName exceeds the 5 MB limit.';
    }
    final signature = KycValidators.detectImageSignature(bytes);
    if (signature == null) {
      return '$fileName must be a valid JPG, JPEG, PNG, or WEBP image.';
    }
    final dimensions = extractImageDimensionsFromBytes(bytes);
    if (dimensions != null) {
      if (dimensions.width < minImageDimension ||
          dimensions.height < minImageDimension) {
        return '$fileName is ${dimensions.width}x${dimensions.height} px. Minimum size is ${minImageDimension}x$minImageDimension px.';
      }
      if (dimensions.width > maxImageDimension ||
          dimensions.height > maxImageDimension) {
        return '$fileName exceeds maximum ${maxImageDimension}x$maxImageDimension px limit.';
      }
    }
    return null;
  }

  static String? validateImagesForSubmit({
    required List<ProductImageItem> images,
    required bool isDraft,
  }) {
    for (final img in images) {
      if (isPlaceholderImageUrl(img.url)) {
        return 'Placeholder URLs are not permitted. Upload genuine product photos.';
      }
    }
    if (images.length > maxProductImages) {
      return 'Maximum $maxProductImages product images allowed.';
    }
    if (!isDraft && images.length < minProductImages) {
      return 'Upload at least $minProductImages product images before submitting for Admin approval.';
    }
    return null;
  }

  static String? validateHighlights({
    required List<String> highlights,
    required bool isDraft,
  }) {
    final cleaned =
        highlights.map((h) => h.trim()).where((h) => h.isNotEmpty).toList();
    if (!isDraft && cleaned.isEmpty) {
      return 'Add at least 1 key highlight before submitting.';
    }
    if (cleaned.length > maxProductHighlights) {
      return 'Maximum $maxProductHighlights highlights allowed.';
    }
    for (final h in cleaned) {
      if (h.length > maxHighlightLength) {
        return 'Each highlight must be at most $maxHighlightLength characters.';
      }
    }
    return null;
  }

  static String? validateDescription({
    required String descriptionHtml,
    required bool isDraft,
  }) {
    final plain = stripHtmlToText(descriptionHtml);
    if (!isDraft && plain.isEmpty) {
      return 'Detailed product description is required before submitting.';
    }
    if (plain.length > maxDescriptionPlainChars) {
      return 'Description text exceeds $maxDescriptionPlainChars characters.';
    }
    return null;
  }

  static String? validateFaqs(List<ProductFaqItem> faqs) {
    if (faqs.length > maxProductFaqs) {
      return 'Maximum $maxProductFaqs product FAQs allowed.';
    }
    for (var i = 0; i < faqs.length; i++) {
      final faq = faqs[i];
      final q = faq.question.trim();
      final a = faq.answer.trim();
      if (q.isEmpty || a.isEmpty) {
        return 'FAQ #${i + 1} must include both a question and an answer.';
      }
      if (q.length > maxFaqQuestionLength) {
        return 'FAQ #${i + 1} question exceeds $maxFaqQuestionLength characters.';
      }
      if (a.length > maxFaqAnswerLength) {
        return 'FAQ #${i + 1} answer exceeds $maxFaqAnswerLength characters.';
      }
    }
    return null;
  }

  static String? validateReturnPolicy(ProductReturnPolicy policy) {
    if (policy.policyType.allowsReturn) {
      if (policy.returnWindowDays < minReturnWindowDays ||
          policy.returnWindowDays > maxReturnWindowDays) {
        return 'Return window must be between $minReturnWindowDays and $maxReturnWindowDays days.';
      }
    }
    if (policy.policyType.allowsExchange) {
      if (policy.exchangeWindowDays < minReturnWindowDays ||
          policy.exchangeWindowDays > maxReturnWindowDays) {
        return 'Exchange window must be between $minReturnWindowDays and $maxReturnWindowDays days.';
      }
    }
    return null;
  }

  static String? validateDynamicCategoryAttributes({
    required List<CategoryFieldSchemaModel> schemas,
    required Map<String, dynamic> values,
    required bool isDraft,
  }) {
    if (isDraft) return null;
    for (final field in schemas) {
      final raw = values[field.fieldKey];
      final isEmptyValue = raw == null ||
          (raw is String && raw.trim().isEmpty) ||
          (raw is List && raw.isEmpty);
      if (field.isRequired && isEmptyValue) {
        return '${field.label} is required for the selected category.';
      }
      if (!isEmptyValue && field.fieldType == 'number') {
        final numeric =
            raw is num ? raw.toDouble() : double.tryParse(raw.toString());
        if (numeric == null) {
          return '${field.label} must be a valid number.';
        }
        if (field.min != null && numeric < field.min!) {
          return '${field.label} must be at least ${field.min}.';
        }
        if (field.max != null && numeric > field.max!) {
          return '${field.label} must be at most ${field.max}.';
        }
      }
    }
    return null;
  }

  static String? validateBulkPricing({
    required List<BulkPricingTier> tiers,
    required double basePrice,
  }) {
    final seenQty = <int>{};
    for (var i = 0; i < tiers.length; i++) {
      final tier = tiers[i];
      if (tier.minQty < 2) {
        return 'Bulk tier #${i + 1} minimum quantity must be at least 2.';
      }
      if (!seenQty.add(tier.minQty)) {
        return 'Duplicate bulk tier minimum quantity (${tier.minQty}).';
      }
      if (tier.price <= 0) {
        return 'Bulk tier #${i + 1} unit price must be greater than ₹0.';
      }
      if (basePrice > 0 && tier.price > basePrice) {
        return 'Bulk tier #${i + 1} unit price cannot exceed base selling price.';
      }
    }
    return null;
  }

  static List<ProductVariantItem> generateVariantMatrix({
    required List<ProductAttributeOptionGroup> groups,
    required String baseSku,
    required double basePrice,
    required double baseMrp,
    required int defaultStock,
  }) {
    final validGroups = groups
        .where((g) => g.name.trim().isNotEmpty && g.values.isNotEmpty)
        .toList();
    if (validGroups.isEmpty) return const <ProductVariantItem>[];

    List<Map<String, String>> combos = <Map<String, String>>[
      <String, String>{}
    ];
    for (final group in validGroups) {
      final next = <Map<String, String>>[];
      for (final combo in combos) {
        for (final val in group.values) {
          final cleanVal = val.trim();
          if (cleanVal.isEmpty) continue;
          next.add(<String, String>{
            ...combo,
            group.name.trim(): cleanVal,
          });
        }
      }
      combos = next;
    }

    final cleanBaseSku = baseSku.trim().isEmpty ? 'SKU' : baseSku.trim();
    return combos.asMap().entries.map((entry) {
      final idx = entry.key;
      final attrs = entry.value;
      final label = attrs.values.join(' / ');
      final suffix = attrs.values
          .map(
            (v) => v
                .toUpperCase()
                .replaceAll(RegExp(r'[^A-Z0-9]+'), '')
                .padRight(2, 'X')
                .substring(
                    0,
                    v
                        .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '')
                        .length
                        .clamp(1, 4)),
          )
          .join('-');
      return ProductVariantItem(
        id: 'var-${idx + 1}',
        label: label,
        sku: '$cleanBaseSku-$suffix',
        price: basePrice > 0 ? basePrice : 1,
        mrp: baseMrp >= basePrice && baseMrp > 0
            ? baseMrp
            : (basePrice > 0 ? basePrice : 1),
        stockCount: defaultStock >= 0 ? defaultStock : 0,
        attributes: attrs,
      );
    }).toList();
  }
}
