import 'food.dart';
import 'health_profile.dart';
import 'meal_entry.dart';

/// Everything the app restores from device-local storage at launch.
class LocalData {
  const LocalData({
    required this.signedIn,
    required this.profile,
    required this.entries,
    required this.customFoods,
  });

  final bool signedIn;
  final HealthProfile profile;
  final List<MealEntry> entries;
  final List<Food> customFoods;
}
