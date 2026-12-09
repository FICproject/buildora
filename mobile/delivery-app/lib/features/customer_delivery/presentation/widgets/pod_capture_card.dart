import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../delivery_requests/domain/entities/delivery_request_entities.dart';
import '../../domain/entities/customer_delivery_entities.dart';

class PodCaptureCard extends StatefulWidget {
  final DeliveryRequestEntity assignment;
  final String recipientName;
  final String deliveryNotes;
  final bool isUploadingPodPhoto;
  final PodEvidenceUploadResult? podPhotoEvidence;
  final Uint8List? podPhotoPreviewBytes;
  final Uint8List? signaturePngBytes;
  final ValueChanged<String> onRecipientChanged;
  final ValueChanged<String> onNotesChanged;
  final Future<bool> Function(List<int> bytes, String fileName) onUploadPhoto;
  final VoidCallback onClearPhoto;
  final ValueChanged<Uint8List> onSignatureCaptured;
  final VoidCallback onClearSignature;

  const PodCaptureCard({
    super.key,
    required this.assignment,
    required this.recipientName,
    required this.deliveryNotes,
    required this.isUploadingPodPhoto,
    this.podPhotoEvidence,
    this.podPhotoPreviewBytes,
    this.signaturePngBytes,
    required this.onRecipientChanged,
    required this.onNotesChanged,
    required this.onUploadPhoto,
    required this.onClearPhoto,
    required this.onSignatureCaptured,
    required this.onClearSignature,
  });

  @override
  State<PodCaptureCard> createState() => _PodCaptureCardState();
}

class _PodCaptureCardState extends State<PodCaptureCard> {
  late final TextEditingController _recipientCtrl;
  late final TextEditingController _notesCtrl;

  @override
  void initState() {
    super.initState();
    _recipientCtrl = TextEditingController(text: widget.recipientName);
    _notesCtrl = TextEditingController(text: widget.deliveryNotes);
  }

  @override
  void didUpdateWidget(covariant PodCaptureCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.assignment.vendorOrderId != oldWidget.assignment.vendorOrderId) {
      _recipientCtrl.text = widget.recipientName;
      _notesCtrl.text = widget.deliveryNotes;
    } else if (_recipientCtrl.text.isEmpty && widget.recipientName.isNotEmpty) {
      _recipientCtrl.text = widget.recipientName;
    }
  }

  @override
  void dispose() {
    _recipientCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: source,
      imageQuality: 80,
      maxWidth: 1600,
    );
    if (picked == null || !mounted) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    await widget.onUploadPhoto(bytes, picked.name);
  }

  Future<void> _openSignaturePad() async {
    final pngBytes = await showDialog<Uint8List>(
      context: context,
      builder: (_) => const _SignaturePadDialog(),
    );
    if (pngBytes != null && mounted) {
      widget.onSignatureCaptured(pngBytes);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final podCap = widget.assignment.podCapabilities;
    final readOnly = widget.assignment.isDelivered ||
        widget.assignment.isDeliveryFailed ||
        widget.assignment.requestStatus == DeliveryRequestStatus.cancelled;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(
            title: 'Proof of Delivery (POD)',
            subtitle:
                'Recipient name is mandatory; delivery photo & signature are supported.',
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            key: const Key('pod_recipient_input'),
            controller: _recipientCtrl,
            enabled: !readOnly,
            decoration: InputDecoration(
              labelText: podCap.recipientNameRequired
                  ? 'Recipient / Site Engineer Name *'
                  : 'Recipient Name',
              hintText: 'Full name of site receiver',
            ),
            onChanged: widget.onRecipientChanged,
          ),
          const SizedBox(height: AppSpacing.md),
          if (podCap.photoSupported) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    podCap.photoRequired
                        ? 'Delivery Site Photo *'
                        : 'Delivery Site Photo (Optional)',
                    style: textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.brandBlue900,
                    ),
                  ),
                ),
                if (widget.podPhotoEvidence != null)
                  const AppStatusBadge(
                    label: 'UPLOADED',
                    tone: AppStatusTone.success,
                  ),
              ],
            ),
            const SizedBox(height: 6),
            if (widget.podPhotoEvidence != null) ...[
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.successBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.safetyGreen.withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.podPhotoPreviewBytes != null) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.memory(
                          widget.podPhotoPreviewBytes!,
                          height: 130,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Row(
                      children: [
                        const Icon(
                          Icons.photo_library_outlined,
                          size: 16,
                          color: AppColors.safetyGreenDark,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            widget.podPhotoEvidence!.fileName,
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.safetyGreenDark,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (!readOnly)
                          TextButton(
                            key: const Key('pod_retake_photo_btn'),
                            onPressed: widget.onClearPhoto,
                            child: const Text('Retake'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ] else if (!readOnly) ...[
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  AppButton(
                    key: const Key('pod_camera_btn'),
                    label: 'Capture Photo',
                    variant: AppButtonVariant.outlined,
                    leadingIcon: Icons.camera_alt_outlined,
                    expand: false,
                    isLoading: widget.isUploadingPodPhoto,
                    onPressed: widget.isUploadingPodPhoto
                        ? null
                        : () => _pickPhoto(ImageSource.camera),
                  ),
                  AppButton(
                    key: const Key('pod_gallery_btn'),
                    label: 'From Gallery',
                    variant: AppButtonVariant.outlined,
                    leadingIcon: Icons.photo_outlined,
                    expand: false,
                    isLoading: widget.isUploadingPodPhoto,
                    onPressed: widget.isUploadingPodPhoto
                        ? null
                        : () => _pickPhoto(ImageSource.gallery),
                  ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.md),
          ],
          if (podCap.signatureSupported) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    podCap.signatureRequired
                        ? 'Customer Signature *'
                        : 'Customer Signature (Optional)',
                    style: textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.brandBlue900,
                    ),
                  ),
                ),
                if (widget.signaturePngBytes != null)
                  const AppStatusBadge(
                    label: 'SIGNED',
                    tone: AppStatusTone.success,
                  ),
              ],
            ),
            const SizedBox(height: 6),
            if (widget.signaturePngBytes != null)
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Image.memory(
                      widget.signaturePngBytes!,
                      height: 80,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                    if (!readOnly)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          key: const Key('pod_clear_signature_btn'),
                          onPressed: widget.onClearSignature,
                          child: const Text('Clear Signature'),
                        ),
                      ),
                  ],
                ),
              )
            else if (!readOnly)
              AppButton(
                key: const Key('pod_capture_signature_btn'),
                label: 'Capture Customer Signature',
                variant: AppButtonVariant.outlined,
                leadingIcon: Icons.draw_outlined,
                expand: false,
                onPressed: _openSignaturePad,
              ),
            const SizedBox(height: AppSpacing.md),
          ],
          TextField(
            key: const Key('pod_notes_input'),
            controller: _notesCtrl,
            enabled: !readOnly,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Handover Remarks (Optional)',
              hintText: 'Unloading bay, condition, or gate note',
            ),
            onChanged: widget.onNotesChanged,
          ),
        ],
      ),
    );
  }
}

class _SignaturePadDialog extends StatefulWidget {
  const _SignaturePadDialog();

  @override
  State<_SignaturePadDialog> createState() => _SignaturePadDialogState();
}

class _SignaturePadDialogState extends State<_SignaturePadDialog> {
  final List<List<Offset>> _strokes = [];
  List<Offset> _currentStroke = [];
  bool _saving = false;

  bool get _hasInk =>
      _strokes.any((s) => s.length >= 2) || _currentStroke.length >= 2;

  Future<void> _savePng() async {
    if (!_hasInk || _saving) return;
    setState(() => _saving = true);
    try {
      const width = 480;
      const height = 220;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(
        recorder,
        const Rect.fromLTWH(0, 0, 480, 220),
      );
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 480, 220),
        Paint()..color = Colors.white,
      );
      final paint = Paint()
        ..color = AppColors.brandBlue900
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;

      for (final stroke in [..._strokes, _currentStroke]) {
        if (stroke.length < 2) continue;
        final path = Path()..moveTo(stroke.first.dx, stroke.first.dy);
        for (int i = 1; i < stroke.length; i++) {
          path.lineTo(stroke[i].dx, stroke[i].dy);
        }
        canvas.drawPath(path, paint);
      }

      final picture = recorder.endRecording();
      final image = await picture.toImage(width, height);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null || !mounted) return;
      Navigator.of(context).pop(byteData.buffer.asUint8List());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Customer Signature'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Ask the customer or site engineer to sign inside the box below.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.textMuted,
                    ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Container(
                height: (MediaQuery.sizeOf(context).height * 0.25).clamp(130.0, 180.0),
                decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.brandBlue600, width: 1.5),
              ),
              child: GestureDetector(
                key: const Key('signature_pad_canvas'),
                onPanStart: (details) {
                  setState(() {
                    _currentStroke = [details.localPosition];
                  });
                },
                onPanUpdate: (details) {
                  setState(() {
                    _currentStroke.add(details.localPosition);
                  });
                },
                onPanEnd: (_) {
                  setState(() {
                    if (_currentStroke.isNotEmpty) {
                      _strokes.add(List.of(_currentStroke));
                      _currentStroke = [];
                    }
                  });
                },
                child: CustomPaint(
                  painter: _SignaturePainter(
                    strokes: [..._strokes, _currentStroke],
                  ),
                ),
              ),
            ),
          ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            setState(() {
              _strokes.clear();
              _currentStroke.clear();
            });
          },
          child: const Text('Clear'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('signature_save_btn'),
          onPressed: _hasInk && !_saving ? _savePng : null,
          child: const Text('Save Signature'),
        ),
      ],
    );
  }
}

class _SignaturePainter extends CustomPainter {
  final List<List<Offset>> strokes;

  const _SignaturePainter({required this.strokes});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.brandBlue900
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    for (final stroke in strokes) {
      if (stroke.length < 2) continue;
      final path = Path()..moveTo(stroke.first.dx, stroke.first.dy);
      for (int i = 1; i < stroke.length; i++) {
        path.lineTo(stroke[i].dx, stroke[i].dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SignaturePainter oldDelegate) => true;
}
