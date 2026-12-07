import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/empty_error_states.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../constants/app_constants.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../providers/core_providers.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_dimensions.dart';
import '../../../../theme/app_spacing.dart';
import '../../../home/presentation/providers/home_providers.dart';
import '../../domain/entities/address_entities.dart';
import '../providers/address_providers.dart';

class ServiceabilityHub {
  final String id;
  final String name;
  final String city;
  final String pincode;
  final String status;
  final String capacity;
  final int avgTurnaroundMins;

  const ServiceabilityHub({
    required this.id,
    required this.name,
    this.city = 'Bengaluru',
    this.pincode = '',
    this.status = 'ONLINE',
    this.capacity = 'HIGH',
    this.avgTurnaroundMins = 45,
  });
}

final serviceabilityZonesProvider =
    FutureProvider.autoDispose<({String city, List<ServiceabilityHub> hubs})>(
        (ref) async {
  final raw = await ref
      .read(apiClientProvider)
      .get<dynamic>(ApiEndpoints.bengaluruZones);
  if (raw is! Map) {
    return (city: 'Bengaluru', hubs: const <ServiceabilityHub>[]);
  }
  final map = Map<String, dynamic>.from(raw);
  final city = (map['city'] ?? 'Bengaluru').toString().trim();
  final rawHubs = map['activeHubs'] is List ? map['activeHubs'] as List : const [];
  final hubs = rawHubs.whereType<Map>().map((item) {
    final m = Map<String, dynamic>.from(item);
    return ServiceabilityHub(
      id: (m['id'] ?? '').toString(),
      name: (m['name'] ?? 'Dark Store Hub').toString(),
      city: (m['city'] ?? city).toString(),
      pincode: (m['pincode'] ?? '').toString(),
      status: (m['status'] ?? 'ONLINE').toString().toUpperCase(),
      capacity: (m['capacity'] ?? 'HIGH').toString().toUpperCase(),
      avgTurnaroundMins: (m['avgTurnaroundMins'] as num?)?.toInt() ?? 45,
    );
  }).toList();
  return (city: city, hubs: hubs);
});

/// Serviceability Zones & Pincode Coverage Checker (`/serviceability`)
/// matching Website Serviceability policy & Bengaluru dark-store network views.
class ServiceabilityZonesScreen extends ConsumerStatefulWidget {
  const ServiceabilityZonesScreen({super.key});

  @override
  ConsumerState<ServiceabilityZonesScreen> createState() =>
      _ServiceabilityZonesScreenState();
}

class _ServiceabilityZonesScreenState
    extends ConsumerState<ServiceabilityZonesScreen> {
  final TextEditingController _pinCtrl = TextEditingController();
  bool _checking = false;
  String? _checkError;
  PincodeServiceabilityInfo? _result;

  @override
  void initState() {
    super.initState();
    final currentPin = ref.read(appShellProvider).pincode;
    if (currentPin.isNotEmpty) {
      _pinCtrl.text = currentPin;
    }
  }

  @override
  void dispose() {
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _verifyPincode() async {
    final pin = _pinCtrl.text.trim();
    if (!AppConstants.isValidPincode(pin)) {
      setState(() {
        _checkError = 'Enter a valid 6-digit Indian pincode.';
        _result = null;
      });
      return;
    }
    setState(() {
      _checking = true;
      _checkError = null;
    });
    try {
      final info = await ref
          .read(addressRepositoryProvider)
          .lookupAndCheckPincode(pin);
      if (!mounted) return;
      setState(() {
        _checking = false;
        _result = info;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _checkError = 'Unable to check serviceability for $pin right now.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final zonesAsync = ref.watch(serviceabilityZonesProvider);

    return Scaffold(
      key: const Key('serviceability_screen_root'),
      appBar: AppBar(title: const Text('Delivery Zones & Serviceability')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: ResponsiveContainer(
            maxWidth: 840,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWhite,
                    borderRadius: AppRadius.xlAll,
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Check Pincode Delivery Coverage',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Verify 60-minute express hub eligibility and free-delivery thresholds for your job site.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              key: const Key('serviceability_pin_input'),
                              controller: _pinCtrl,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(6),
                              ],
                              decoration: InputDecoration(
                                labelText: '6-Digit Site Pincode',
                                errorText: _checkError,
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          BuildoraPrimaryButton(
                            key: const Key('serviceability_check_btn'),
                            label: _checking ? 'Checking...' : 'Check',
                            isLoading: _checking,
                            fullWidth: false,
                            onPressed: _verifyPincode,
                          ),
                        ],
                      ),
                      if (_result != null) ...[
                        const SizedBox(height: AppSpacing.md),
                        Container(
                          key: const Key('serviceability_result_card'),
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: _result!.isServiceable
                                ? AppColors.successBg
                                : AppColors.warningBg,
                            borderRadius: AppRadius.mdAll,
                            border: Border.all(
                              color: _result!.isServiceable
                                  ? AppColors.success.withValues(alpha: 0.35)
                                  : AppColors.warningBorder,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    _result!.isServiceable
                                        ? Icons.check_circle_outline_rounded
                                        : Icons.info_outline_rounded,
                                    color: _result!.isServiceable
                                        ? AppColors.actionGreen
                                        : AppColors.brandOrange700,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _result!.isServiceable
                                          ? '${_result!.city} (${_result!.pincode}) — ${_result!.etaText.isNotEmpty ? _result!.etaText : "Serviceable"}'
                                          : 'Pincode ${_result!.pincode}: ${_result!.message.isNotEmpty ? _result!.message : "Delivery expansion in progress"}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (_result!.isServiceable) ...[
                                const SizedBox(height: AppSpacing.xs),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    key: const Key(
                                        'serviceability_apply_pin_btn'),
                                    onPressed: () async {
                                      await ref
                                          .read(homeProvider.notifier)
                                          .updateDeliveryLocation(
                                            city: _result!.city.isNotEmpty
                                                ? _result!.city
                                                : 'Bengaluru',
                                            pincode: _result!.pincode,
                                            isServiceable: true,
                                            etaMinutes: _result!.etaMinutes,
                                            etaText: _result!.etaText,
                                            deliveryMessage: _result!.message,
                                          );
                                      if (!context.mounted) return;
                                      Navigator.of(context).pop();
                                    },
                                    child: const Text(
                                        'Use This Delivery Pincode →'),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                zonesAsync.when(
                  loading: () => const Center(
                    child: Padding(
                      padding: EdgeInsets.all(AppSpacing.xl),
                      child: CircularProgressIndicator(),
                    ),
                  ),
                  error: (e, _) => BuildoraErrorState(
                    message: 'Unable to load dark-store dispatch hubs.',
                    onRetry: () => ref.invalidate(serviceabilityZonesProvider),
                  ),
                  data: (data) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${data.city} Dark-Store Dispatch Hubs (${data.hubs.length})',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (data.hubs.isEmpty)
                        const Text('No active hubs configured right now.')
                      else
                        for (final hub in data.hubs)
                          Container(
                            margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                            padding: const EdgeInsets.all(AppSpacing.md),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceWhite,
                              borderRadius: AppRadius.lgAll,
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: AppColors.brandBlue50,
                                    borderRadius: AppRadius.mdAll,
                                  ),
                                  child: const Icon(
                                    Icons.warehouse_outlined,
                                    color: AppColors.brandBlue900,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        hub.name,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        [
                                          if (hub.pincode.isNotEmpty)
                                            'PIN ${hub.pincode}',
                                          '${hub.avgTurnaroundMins} mins dispatch',
                                          'Capacity: ${hub.capacity}',
                                        ].join(' • '),
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: AppColors.textSecondary,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                                StatusBadge(
                                  label: hub.status,
                                  tone: hub.status == 'ONLINE'
                                      ? StatusBadgeTone.success
                                      : StatusBadgeTone.warning,
                                ),
                              ],
                            ),
                          ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
