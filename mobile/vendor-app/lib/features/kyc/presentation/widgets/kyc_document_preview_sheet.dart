import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../data/models/kyc_models.dart';

typedef PrivateDocBytesFetcher = Future<Uint8List> Function(
  String docId, {
  bool download,
});

class KycDocumentPreviewSheet extends StatefulWidget {
  const KycDocumentPreviewSheet({
    super.key,
    required this.document,
    required this.fetchBytes,
    this.onShareFile,
  });

  final KycDocumentRecord document;
  final PrivateDocBytesFetcher fetchBytes;
  final Future<void> Function(Uint8List bytes, String fileName)? onShareFile;

  static Future<void> show(
    BuildContext context, {
    required KycDocumentRecord document,
    required PrivateDocBytesFetcher fetchBytes,
    Future<void> Function(Uint8List bytes, String fileName)? onShareFile,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusXl),
        ),
      ),
      builder: (_) => KycDocumentPreviewSheet(
        document: document,
        fetchBytes: fetchBytes,
        onShareFile: onShareFile,
      ),
    );
  }

  @override
  State<KycDocumentPreviewSheet> createState() =>
      _KycDocumentPreviewSheetState();
}

class _KycDocumentPreviewSheetState extends State<KycDocumentPreviewSheet> {
  Uint8List? _bytes;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadBytes();
  }

  Future<void> _loadBytes() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final bytes =
          await widget.fetchBytes(widget.document.id, download: false);
      if (mounted) {
        setState(() {
          _bytes = bytes;
          _isLoading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = 'Unable to load encrypted document preview: $error';
        });
      }
    }
  }

  Future<void> _downloadOrShare() async {
    setState(() => _isSaving = true);
    try {
      final bytes =
          _bytes ?? await widget.fetchBytes(widget.document.id, download: true);
      if (widget.onShareFile != null) {
        await widget.onShareFile!(bytes, widget.document.fileName);
      } else {
        final dir = await getTemporaryDirectory();
        final safeName = widget.document.fileName.replaceAll(
          RegExp(r'[^a-zA-Z0-9._-]'),
          '_',
        );
        final file = File('${dir.path}/$safeName');
        await file.writeAsBytes(bytes, flush: true);
        await SharePlus.instance.share(
          ShareParams(
            files: <XFile>[XFile(file.path)],
            text: widget.document.title,
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Download failed: $error')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final doc = widget.document;

    return Padding(
      padding: AppSpacing.screenPadding,
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.78,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(doc.title, style: AppTextStyles.titleMedium),
                      Text(
                        '${doc.fileName} · v${doc.version} · Private Compliance Vault',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const Divider(),
            Expanded(
              child: Center(
                child: _isLoading
                    ? const CircularProgressIndicator()
                    : _error != null
                        ? Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              const Icon(
                                Icons.lock_outline_rounded,
                                size: 44,
                                color: AppColors.danger,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: AppTextStyles.bodyMedium,
                              ),
                              const SizedBox(height: AppSpacing.md),
                              AppButton(
                                label: 'Retry Secure Fetch',
                                fullWidth: false,
                                onPressed: _loadBytes,
                              ),
                            ],
                          )
                        : doc.isPdf
                            ? _buildPdfSummary(_bytes!)
                            : InteractiveViewer(
                                minScale: 0.8,
                                maxScale: 4.0,
                                child: Image.memory(
                                  _bytes!,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, __, ___) => Text(
                                    'Verified private file received (${_bytes!.length} bytes). Use Download / Share to open externally.',
                                    textAlign: TextAlign.center,
                                    style: AppTextStyles.bodyMedium,
                                  ),
                                ),
                              ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: 'Download / Open Copy',
              icon: Icons.download_rounded,
              isLoading: _isSaving,
              onPressed: _isLoading || _error != null ? null : _downloadOrShare,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPdfSummary(Uint8List bytes) {
    final kb = (bytes.length / 1024).toStringAsFixed(1);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColors.primarySoft,
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          ),
          child: const Icon(
            Icons.picture_as_pdf_rounded,
            size: 56,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          widget.document.fileName,
          style: AppTextStyles.titleMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Authenticated PDF ($kb KB) fetched securely with vendor token.\nTap Download / Open Copy to view in your PDF reader.',
          textAlign: TextAlign.center,
          style: AppTextStyles.caption.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
