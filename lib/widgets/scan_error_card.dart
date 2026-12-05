import 'package:flutter/material.dart';

import '../models/scan_estimate.dart';
import '../theme/app_colors.dart';
import 'section_card.dart';

/// Error and recovery banner shown when a scan fails or detects non-food.
class ScanErrorCard extends StatelessWidget {
  const ScanErrorCard({
    super.key,
    required this.message,
    required this.kind,
    required this.retryable,
    required this.hasPhoto,
    required this.onRetry,
    required this.onRetake,
    required this.onEnterFromLabel,
    required this.onManualEntry,
  });

  final String message;
  final ScannerErrorKind kind;
  final bool retryable;
  final bool hasPhoto;
  final VoidCallback onRetry;
  final VoidCallback onRetake;
  final VoidCallback onEnterFromLabel;
  final VoidCallback onManualEntry;

  @override
  Widget build(BuildContext context) {
    final showRetake = kind == ScannerErrorKind.nonFood ||
        kind == ScannerErrorKind.unclear ||
        kind == ScannerErrorKind.packaged ||
        kind == ScannerErrorKind.unsupported;
    return SectionCard(
      color: const Color(0xFFFFF8F6),
      borderColor: const Color(0xFFEBCBC6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.error_outline_rounded,
                  color: AppColors.danger,
                  size: 18,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 12,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (retryable && hasPhoto)
                OutlinedButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Try again'),
                ),
              if (kind == ScannerErrorKind.packaged)
                FilledButton.icon(
                  onPressed: onEnterFromLabel,
                  icon: const Icon(Icons.receipt_long_outlined, size: 18),
                  label: const Text('Enter from label'),
                ),
              if (showRetake)
                OutlinedButton.icon(
                  onPressed: onRetake,
                  icon: const Icon(Icons.camera_alt_outlined, size: 18),
                  label: const Text('Retake photo'),
                ),
              OutlinedButton.icon(
                onPressed: onManualEntry,
                icon: const Icon(Icons.edit_note_rounded, size: 18),
                label: const Text('Add food manually'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
