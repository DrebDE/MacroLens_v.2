import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../utils/validators.dart';

/// Modal dialog for recording a new on-device weight check-in.
class WeightUpdateDialog extends StatefulWidget {
  const WeightUpdateDialog({super.key, required this.initialWeight});

  final double initialWeight;

  @override
  State<WeightUpdateDialog> createState() => _WeightUpdateDialogState();
}

class _WeightUpdateDialogState extends State<WeightUpdateDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialWeight == 0
        ? ''
        : widget.initialWeight.toStringAsFixed(1),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final parsed = parseNumericInput(_controller.text)!;
    Navigator.of(context).pop(parsed);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Update current weight'),
        content: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Log a check-in to keep your weight history and daily targets up to date. Saved on this device only.',
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _controller,
                  autofocus: true,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: const InputDecoration(
                    labelText: 'Current weight',
                    suffixText: 'kg',
                    prefixIcon: Icon(Icons.monitor_weight_outlined),
                  ),
                  validator: (value) {
                    final parsed = parseNumericInput(value ?? '');
                    if (parsed == null ||
                        !parsed.isFinite ||
                        parsed < 30 ||
                        parsed > 350) {
                      return 'Enter a weight from 30 to 350 kg.';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: _submit,
            child: const Text('Save weight'),
          ),
        ],
      );
}
