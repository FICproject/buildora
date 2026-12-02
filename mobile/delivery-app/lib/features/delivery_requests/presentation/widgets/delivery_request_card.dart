import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../domain/entities/delivery_request_entities.dart';
import 'request_countdown_badge.dart';

class DeliveryRequestCard extends StatelessWidget {
  final DeliveryRequestEntity request;
  final bool isSubmitting;
  final VoidCallback onOpenDetails;
  final VoidCallback? onAccept;
  final VoidCallback? onReject;
  final VoidCallback? onCountdownExpired;

  const DeliveryRequestCard({
    super.key,
    required this.request,
    required this.isSubmitting,
    required this.onOpenDetails,
    this.onAccept,
    this.onReject,
    this.onCountdownExpired,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final expiredNow = request.isEffectivelyExpired(DateTime.now().toUtc());
    final (statusLabel, tone) = _statusPresentation(
      expiredNow &&
              request.requestStatus == DeliveryRequestStatus.pendingResponse
          ? DeliveryRequestStatus.expired
          : request.requestStatus,
    );

    final weightText = request.packing.totalWeightKg != null
        ? '${request.packing.totalWeightKg!.toStringAsFixed(request.packing.totalWeightKg! % 1 == 0 ? 0 : 1)} kg'
        : null;
    final pkgText = request.packing.packageCount != null
        ? '${request.packing.packageCount} pkg'
        : null;
    final dims = request.packing.dimensions;
    final distText = request.metrics.distanceKm != null
        ? '${request.metrics.distanceKm!.toStringAsFixed(1)} km'
        : null;

    final showActions =
        request.requestStatus == DeliveryRequestStatus.pendingResponse &&
            !expiredNow;

    return AppCard(
      key: Key('request_card_${request.vendorOrderId}'),
      onTap: onOpenDetails,
      borderColor: request.requestStatus == DeliveryRequestStatus.accepted
          ? AppColors.safetyGreen.withValues(alpha: 0.45)
          : AppColors.borderLight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '#${request.orderNumber}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.brandBlue900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      request.vendorName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AppStatusBadge(label: statusLabel, tone: tone),
            ],
          ),
          if (request.requestStatus == DeliveryRequestStatus.pendingResponse &&
              request.timing.expiresAt != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: RequestCountdownBadge(
                expiresAtIso: request.timing.expiresAt,
                onExpired: onCountdownExpired,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          _LocationLine(
            icon: Icons.storefront_outlined,
            iconColor: AppColors.brandBlue700,
            label: 'Pickup • ${request.pickup.warehouseName}',
            value: request.pickup.address.isNotEmpty
                ? request.pickup.address
                : request.pickup.area,
          ),
          const SizedBox(height: 8),
          _LocationLine(
            icon: Icons.location_on_outlined,
            iconColor: AppColors.brandOrange500,
            label: 'Drop Site',
            value: request.delivery.address.isNotEmpty
                ? request.delivery.address
                : request.delivery.area,
          ),
          if (request.productSummary.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              request.productSummary,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (pkgText != null)
                _MetaChip(icon: Icons.inventory_2_outlined, label: pkgText),
              if (weightText != null)
                _MetaChip(icon: Icons.scale_outlined, label: weightText),
              if (dims != null && dims.isNotEmpty)
                _MetaChip(icon: Icons.straighten_outlined, label: dims),
              if (distText != null)
                _MetaChip(icon: Icons.route_outlined, label: distText),
              _MetaChip(
                icon: Icons.local_shipping_outlined,
                label: request.vehicle.requiredVehicleType,
              ),
              if (request.packing.fragileHandling)
                const _MetaChip(
                  icon: Icons.warning_amber_rounded,
                  label: 'FRAGILE',
                  highlight: true,
                ),
            ],
          ),
          if (request.timing.createdAt != null) ...[
            const SizedBox(height: 8),
            Text(
              'Requested: ${_shortTime(request.timing.offeredAt ?? request.timing.createdAt!)}',
              style: textTheme.labelSmall?.copyWith(color: AppColors.textMuted),
            ),
          ],
          if (showActions) ...[
            const SizedBox(height: AppSpacing.md),
            LayoutBuilder(
              builder: (context, constraints) {
                final acceptBtn = AppButton(
                  key: Key('accept_btn_${request.vendorOrderId}'),
                  label:
                      request.canAccept ? 'Accept Request' : 'Ineligible Load',
                  variant: AppButtonVariant.safety,
                  isLoading: isSubmitting,
                  onPressed:
                      (!request.canAccept || isSubmitting) ? null : onAccept,
                );
                final rejectBtn = AppButton(
                  key: Key('reject_btn_${request.vendorOrderId}'),
                  label: 'Decline',
                  variant: AppButtonVariant.outlined,
                  onPressed: isSubmitting ? null : onReject,
                );

                if (constraints.maxWidth < 290 && request.canReject) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      acceptBtn,
                      const SizedBox(height: AppSpacing.sm),
                      rejectBtn,
                    ],
                  );
                }

                return Row(
                  children: [
                    if (request.canReject) ...[
                      Expanded(flex: 2, child: rejectBtn),
                      const SizedBox(width: AppSpacing.md),
                    ],
                    Expanded(flex: 3, child: acceptBtn),
                  ],
                );
              },
            ),
          ] else if (request.requestStatus ==
              DeliveryRequestStatus.accepted) ...[
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: 'View Assignment Details',
              variant: AppButtonVariant.secondary,
              leadingIcon: Icons.visibility_outlined,
              onPressed: onOpenDetails,
            ),
          ],
        ],
      ),
    );
  }

  (String, AppStatusTone) _statusPresentation(DeliveryRequestStatus st) {
    return switch (st) {
      DeliveryRequestStatus.pendingResponse => (
          'New Request',
          AppStatusTone.info
        ),
      DeliveryRequestStatus.accepted => ('Accepted', AppStatusTone.success),
      DeliveryRequestStatus.rejected => ('Declined', AppStatusTone.neutral),
      DeliveryRequestStatus.expired => ('Expired', AppStatusTone.warning),
      DeliveryRequestStatus.cancelled => ('Cancelled', AppStatusTone.error),
    };
  }

  String _shortTime(String rawIso) {
    final dt = DateTime.tryParse(rawIso)?.toLocal();
    if (dt == null) return rawIso;
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')} $hh:$mm';
  }
}

class _LocationLine extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;

  const _LocationLine({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 17, color: iconColor),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelSmall?.copyWith(
                  color: AppColors.textMuted,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                value,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MetaChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool highlight;

  const _MetaChip({
    required this.icon,
    required this.label,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final bg = highlight ? AppColors.warningBg : AppColors.surfaceSubtle;
    final fg = highlight ? AppColors.warning : AppColors.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
