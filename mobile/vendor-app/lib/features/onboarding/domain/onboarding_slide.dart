import 'package:flutter/material.dart';

import '../../../core/constants/app_assets.dart';

/// Descriptor for a single BUILDORA 60 Vendor onboarding introduction screen.
class OnboardingSlide {
  const OnboardingSlide({
    required this.title,
    required this.description,
    required this.assetPath,
    required this.badgeLabel,
    required this.fallbackIcon,
  });

  final String title;
  final String description;
  final String assetPath;
  final String badgeLabel;
  final IconData fallbackIcon;
}

/// Official 3-screen onboarding sequence introducing the BUILDORA 60 Vendor workflow.
abstract final class VendorOnboardingSlides {
  static const List<OnboardingSlide> items = <OnboardingSlide>[
    OnboardingSlide(
      title: 'Grow Your Business with BUILDORA 60',
      description:
          'Bring your construction materials business online and connect with customers looking for quality products and reliable vendors.',
      assetPath: AppAssets.onboardingGrowBusiness,
      badgeLabel: 'Digital Storefront',
      fallbackIcon: Icons.storefront_rounded,
    ),
    OnboardingSlide(
      title: 'Manage Your Products Easily',
      description:
          'Manage your product catalogue, pricing, inventory, and product information through one convenient platform.',
      assetPath: AppAssets.onboardingManageProducts,
      badgeLabel: 'Catalog & Stock',
      fallbackIcon: Icons.inventory_2_rounded,
    ),
    OnboardingSlide(
      title: 'Manage Orders with Confidence',
      description:
          'Receive customer orders, prepare construction materials, and coordinate vendor pickups through the BUILDORA 60 platform.',
      assetPath: AppAssets.onboardingOrdersPickup,
      badgeLabel: 'Order Fulfilment',
      fallbackIcon: Icons.local_shipping_rounded,
    ),
  ];
}
