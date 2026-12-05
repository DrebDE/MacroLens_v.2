import 'package:flutter/material.dart';

/// Everyday hand-cue reference item used by the offline no-scale portion guide.
class PortionCue {
  const PortionCue({
    required this.icon,
    required this.title,
    required this.grams,
    required this.examples,
  });

  final IconData icon;
  final String title;
  final double grams;
  final String examples;
}
