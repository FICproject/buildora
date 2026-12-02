import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_radius.dart';

/// Displays a live MM:SS countdown ONLY when backend provides `expiresAt`.
/// Triggers [onExpired] once upon reaching zero so backend state refreshes cleanly.
class RequestCountdownBadge extends StatefulWidget {
  final String? expiresAtIso;
  final VoidCallback? onExpired;

  const RequestCountdownBadge({
    super.key,
    required this.expiresAtIso,
    this.onExpired,
  });

  @override
  State<RequestCountdownBadge> createState() => _RequestCountdownBadgeState();
}

class _RequestCountdownBadgeState extends State<RequestCountdownBadge> {
  Timer? _timer;
  Duration? _remaining;
  bool _notifiedExpired = false;

  @override
  void initState() {
    super.initState();
    _syncClock();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      _syncClock();
    });
  }

  @override
  void didUpdateWidget(covariant RequestCountdownBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.expiresAtIso != widget.expiresAtIso) {
      _notifiedExpired = false;
      _syncClock();
    }
  }

  void _syncClock() {
    final raw = widget.expiresAtIso;
    final exp = raw != null ? DateTime.tryParse(raw) : null;
    if (exp == null) {
      if (_remaining != null && mounted) {
        setState(() => _remaining = null);
      }
      return;
    }

    final diff = exp.difference(DateTime.now().toUtc());
    if (diff.isNegative || diff == Duration.zero) {
      if (mounted) {
        setState(() => _remaining = Duration.zero);
      }
      if (!_notifiedExpired) {
        _notifiedExpired = true;
        widget.onExpired?.call();
      }
      return;
    }

    if (mounted) {
      setState(() => _remaining = diff);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rem = _remaining;
    if (rem == null) return const SizedBox.shrink();

    final isExpired = rem <= Duration.zero;
    final mins = rem.inMinutes.clamp(0, 999);
    final secs = (rem.inSeconds % 60).clamp(0, 59);
    final formatted = isExpired
        ? 'Expired'
        : '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')} left';

    final isUrgent = !isExpired && rem.inSeconds <= 120;
    final bg = isExpired
        ? AppColors.errorBg
        : isUrgent
            ? AppColors.warningBg
            : AppColors.infoBg;
    final fg = isExpired
        ? AppColors.error
        : isUrgent
            ? AppColors.warning
            : AppColors.brandBlue900;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.pillAll,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.timer_outlined, size: 13, color: fg),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              formatted,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
