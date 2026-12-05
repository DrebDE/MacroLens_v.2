import 'package:flutter/material.dart';

import '../models/portion_cue.dart';

/// Everyday visual hand cues for estimating edible portions without a food scale.
const portionCues = <PortionCue>[
  PortionCue(
    icon: Icons.rice_bowl_outlined,
    title: 'Cupped hand / 1 cup cooked',
    grams: 150,
    examples: 'Steamed white rice, garlic rice, cooked pasta, oatmeal',
  ),
  PortionCue(
    icon: Icons.back_hand_outlined,
    title: 'Palm of your hand',
    grams: 90,
    examples: 'Grilled chicken breast, fish fillet, steak, pork chop',
  ),
  PortionCue(
    icon: Icons.sports_mma_outlined,
    title: 'Closed fist / 1 medium piece',
    grams: 120,
    examples: 'Medium banana, apple, baked potato, cooked vegetables',
  ),
  PortionCue(
    icon: Icons.ramen_dining_outlined,
    title: 'Medium bowl / full serving',
    grams: 250,
    examples: 'Adobo, sinigang, soup, pancit, mixed rice bowl',
  ),
  PortionCue(
    icon: Icons.egg_outlined,
    title: '1 large egg or small roll',
    grams: 50,
    examples: 'Boiled or fried egg, 1–2 pieces pandesal',
  ),
  PortionCue(
    icon: Icons.spa_outlined,
    title: 'Small handful',
    grams: 30,
    examples: 'Almonds, roasted peanuts, granola, potato chips',
  ),
  PortionCue(
    icon: Icons.thumb_up_alt_outlined,
    title: 'Thumb tip / 1 tablespoon',
    grams: 15,
    examples: 'Cooking oil, butter, peanut butter, mayo, salad dressing',
  ),
];
