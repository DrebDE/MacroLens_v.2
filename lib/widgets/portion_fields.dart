import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/portion_unit.dart';

/// Lays out two form controls side-by-side when wide enough, and automatically
/// stacks them vertically on narrow phones or with enlarged text.
class ResponsiveFieldPair extends StatelessWidget {
  const ResponsiveFieldPair({
    super.key,
    required this.first,
    required this.second,
    this.secondWidth,
    this.minSideBySideWidth = 300,
    this.spacing = 10,
  });

  final Widget first;
  final Widget second;
  final double? secondWidth;
  final double minSideBySideWidth;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return LayoutBuilder(
      builder: (context, constraints) {
        final effectiveWidth = constraints.maxWidth / math.max(1.0, textScale);
        final shouldStack =
            constraints.maxWidth < minSideBySideWidth || effectiveWidth < 260;
        if (shouldStack) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              first,
              SizedBox(height: spacing),
              second,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: first),
            SizedBox(width: spacing),
            if (secondWidth != null)
              SizedBox(width: secondWidth, child: second)
            else
              Expanded(child: second),
          ],
        );
      },
    );
  }
}

/// Portion numeric input paired with a grams/ounces selector that stacks
/// vertically on narrow screens or with enlarged text.
class PortionUnitFields extends StatelessWidget {
  const PortionUnitFields({
    super.key,
    required this.controller,
    required this.unit,
    required this.onUnitChanged,
    required this.onAmountChanged,
    this.amountLabel = 'Portion',
    this.unitLabel = 'Unit',
    this.prefixIcon = Icons.scale_outlined,
    this.validator,
    this.textInputAction = TextInputAction.done,
    this.unitFieldKey,
  });

  final TextEditingController controller;
  final PortionUnit unit;
  final ValueChanged<PortionUnit> onUnitChanged;
  final ValueChanged<String> onAmountChanged;
  final String amountLabel;
  final String unitLabel;
  final IconData prefixIcon;
  final FormFieldValidator<String>? validator;
  final TextInputAction textInputAction;
  final Key? unitFieldKey;

  @override
  Widget build(BuildContext context) {
    final amountField = TextFormField(
      controller: controller,
      onChanged: onAmountChanged,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: textInputAction,
      decoration: InputDecoration(
        labelText: amountLabel,
        prefixIcon: Icon(prefixIcon),
      ),
      validator: validator,
    );
    final unitField = DropdownButtonFormField<PortionUnit>(
      key: unitFieldKey ?? ValueKey<PortionUnit>(unit),
      initialValue: unit,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: unitLabel,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 15,
        ),
      ),
      items: PortionUnit.values
          .map(
            (value) => DropdownMenuItem<PortionUnit>(
              value: value,
              child: Text(value.label, overflow: TextOverflow.ellipsis),
            ),
          )
          .toList(),
      onChanged: (value) {
        if (value != null && value != unit) {
          onUnitChanged(value);
        }
      },
    );
    return ResponsiveFieldPair(
      first: amountField,
      second: unitField,
      secondWidth: 132,
      minSideBySideWidth: 310,
      spacing: 10,
    );
  }
}
