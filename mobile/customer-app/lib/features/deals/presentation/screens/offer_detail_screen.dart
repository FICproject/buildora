import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../common/widgets/storefront_product_grid.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../../checkout/presentation/providers/checkout_providers.dart';
import '../../domain/entities/deal_entities.dart';
import '../providers/deals_providers.dart';

/// Full details, eligibility, backend `/offers/validate` test, and applicable products
/// for a specific coupon or promotion (`RouteNames.dealDetail`).
class OfferDetailScreen extends ConsumerWidget {
  final String idOrCode;

  const OfferDetailScreen({super.key, required this.idOrCode});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(dealOfferDetailProvider(idOrCode));
    final dealsState = ref.watch(dealsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Offer Details')),
      body: SafeArea(
        child: detailAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => BuildoraErrorState(
            message: e.toString().replaceFirst('Exception: ', ''),
            onRetry: () => ref.invalidate(dealOfferDetailProvider(idOrCode)),
          ),
          data: (detail) {
            final isCoupon = detail.offerType == 'COUPON';
            final coupon = detail.coupon;
            final promo = detail.promotion;
            final title = coupon?.title ?? promo?.title ?? 'Offer';
            final description = coupon?.description ?? promo?.description ?? '';
            final isExpired = coupon?.isExpired ?? promo?.isExpired ?? false;
            final isEligible = coupon?.isEligible ?? promo?.isEligible ?? false;
            final reason =
                coupon?.eligibilityReason ?? promo?.eligibilityReason;
            final tier = coupon?.minMembershipTier ?? promo?.minMembershipTier;
            final expiry = coupon?.expiryDate ?? promo?.endDate;

            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
              child: ResponsiveContainer(
                maxWidth: 780,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceWhite,
                        borderRadius: AppRadius.xlAll,
                        border: Border.all(color: AppColors.border),
                        boxShadow: AppShadows.card,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              StatusBadge(
                                label: coupon?.discountBadge ??
                                    promo?.discountBadge ??
                                    'OFFER',
                                tone: isExpired
                                    ? StatusBadgeTone.error
                                    : StatusBadgeTone.success,
                              ),
                              if (isExpired)
                                const StatusBadge(
                                  label: 'EXPIRED',
                                  tone: StatusBadgeTone.error,
                                ),
                              if (tier != null)
                                StatusBadge(
                                  label: '$tier MEMBERSHIP',
                                  tone: isEligible
                                      ? StatusBadgeTone.info
                                      : StatusBadgeTone.warning,
                                ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            title,
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          if (coupon != null) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.brandBlue50,
                                    borderRadius: AppRadius.smAll,
                                    border: Border.all(
                                        color: AppColors.brandBlue500),
                                  ),
                                  child: Text(
                                    coupon.code,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.brandBlue900,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.copy_rounded),
                                  onPressed: () {
                                    Clipboard.setData(
                                        ClipboardData(text: coupon.code));
                                    BuildoraFeedback.showSnackbar(
                                      context,
                                      message:
                                          'Coupon code ${coupon.code} copied.',
                                      tone: BuildoraFeedbackTone.info,
                                    );
                                  },
                                ),
                              ],
                            ),
                          ],
                          if (description.isNotEmpty) ...[
                            const SizedBox(height: AppSpacing.md),
                            Text(description,
                                style: Theme.of(context).textTheme.bodyMedium),
                          ],
                          const SizedBox(height: AppSpacing.md),
                          if (coupon != null && coupon.minOrderValue > 0)
                            Text(
                              'Minimum order value: ₹${coupon.minOrderValue.round()}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          if (expiry != null)
                            Text(
                              'Expires on: ${DateFormat('dd MMM yyyy').format(expiry.toLocal())}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          if (reason != null && reason.isNotEmpty) ...[
                            const SizedBox(height: AppSpacing.md),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(AppSpacing.md),
                              decoration: BoxDecoration(
                                color: AppColors.warningBg,
                                borderRadius: AppRadius.mdAll,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    reason,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(fontWeight: FontWeight.w600),
                                  ),
                                  if (tier != null) ...[
                                    const SizedBox(height: 6),
                                    TextButton(
                                      onPressed: () =>
                                          context.push(RouteNames.membership),
                                      child: const Text(
                                          'Unlock with Membership →'),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.lg),
                          BuildoraPrimaryButton(
                            key: const Key('offer_validate_apply_btn'),
                            label: isExpired
                                ? 'Offer Expired'
                                : isCoupon
                                    ? 'Validate & Apply Coupon'
                                    : 'Validate Eligibility',
                            isLoading: dealsState.isValidatingOffer,
                            onPressed: isExpired
                                ? null
                                : () => _validate(context, ref, detail),
                          ),
                        ],
                      ),
                    ),
                    if (dealsState.lastValidation != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      _ValidationFeedbackCard(dealsState.lastValidation!),
                    ],
                    if (detail.applicableProducts.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xl),
                      Text(
                        'Eligible Products (${detail.applicableProducts.length})',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      StorefrontProductGrid(
                        products: detail.applicableProducts,
                        fallbackRoute: RouteNames.deals,
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _validate(
    BuildContext context,
    WidgetRef ref,
    DealOfferDetail detail,
  ) async {
    final res = await ref.read(dealsProvider.notifier).validateOffer(
          code: detail.coupon?.code,
          promotionId: detail.promotion?.id,
        );
    if (!context.mounted) return;
    if (res.valid && detail.coupon != null) {
      await ref
          .read(checkoutProvider.notifier)
          .applyCoupon(detail.coupon!.code);
      if (!context.mounted) return;
      BuildoraFeedback.showSnackbar(
        context,
        message: 'Coupon ${detail.coupon!.code} applied for checkout.',
        tone: BuildoraFeedbackTone.success,
      );
    } else if (!res.valid) {
      BuildoraFeedback.showSnackbar(
        context,
        message: res.reason ?? 'Offer validation failed.',
        tone: BuildoraFeedbackTone.error,
      );
    }
  }
}

class _ValidationFeedbackCard extends StatelessWidget {
  final DealOfferValidationResult res;

  const _ValidationFeedbackCard(this.res);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: res.valid ? AppColors.successBg : AppColors.errorBg,
        borderRadius: AppRadius.lgAll,
      ),
      child: Text(
        res.valid
            ? '${res.message ?? 'Offer validated!'} Estimated savings: ₹${res.discountAmount.round()}'
            : (res.reason ?? 'Not eligible for this offer.'),
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: res.valid ? AppColors.actionGreenDark : AppColors.error,
            ),
      ),
    );
  }
}
