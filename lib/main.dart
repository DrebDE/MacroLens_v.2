import 'package:flutter/material.dart';

import 'catalog.dart';
import 'models.dart';
import 'scanner_service.dart';
import 'screens/edit_entry_page.dart';
import 'screens/food_log_page.dart';
import 'screens/login_page.dart';
import 'screens/profile_page.dart';
import 'screens/scanner_page.dart';
import 'screens/today_page.dart';
import 'storage.dart';
import 'theme.dart';
import 'ui/common.dart';

void main() => runApp(const MacroLensApp());

class MacroLensApp extends StatefulWidget {
  const MacroLensApp({
    super.key,
    @visibleForTesting this.scannerService,
  });

  final ScannerService? scannerService;

  @override
  State<MacroLensApp> createState() => _MacroLensAppState();
}

class _MacroLensAppState extends State<MacroLensApp> {
  final store = LocalStore();
  final messengerKey = GlobalKey<ScaffoldMessengerState>();
  final entries = <MealEntry>[];
  final customFoods = <Food>[];
  FoodCatalog foodCatalog = FoodCatalog.active;
  HealthProfile profile = HealthProfile();

  bool signedIn = false;
  bool sessionLoaded = false;
  bool profileConfigured = false;
  bool storageWarningShown = false;

  int tab = 0;
  int _returnTabAfterLog = 0;
  DateTime selectedDay = dateOnly(DateTime.now());
  DateTime scannerTargetDay = dateOnly(DateTime.now());
  String scannerTargetMeal = defaultMealForNow();
  int scannerTargetVersion = 0;

  late final ThemeData appTheme = buildAppTheme();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final data = await store.load();
    if (!mounted) return;
    setState(() {
      signedIn = data.signedIn;
      profile = data.profile;
      profileConfigured = profile.isComplete;
      entries
        ..clear()
        ..addAll(data.entries);
      customFoods
        ..clear()
        ..addAll(data.customFoods);
      sessionLoaded = true;
    });
    FoodCatalog.loadDefault().then((loadedCatalog) {
      if (!mounted) return;
      if (!identical(foodCatalog, loadedCatalog)) {
        setState(() => foodCatalog = loadedCatalog);
      }
    });
  }

  Future<void> _continueDemo(String? displayName) async {
    await store.saveSignedIn(true);
    final trimmed = (displayName ?? '').trim();
    if (!profileConfigured && trimmed.isNotEmpty) {
      profile.name = trimmed;
    }
    if (!mounted) return;
    setState(() => signedIn = true);
  }

  Future<void> _saveProfile(HealthProfile updated) async {
    await store.saveProfile(updated);
    if (!mounted) return;
    setState(() {
      profile.copyFrom(updated);
      profileConfigured = profile.isComplete;
    });
  }

  Future<void> _signOut() async {
    try {
      await store.saveSignedIn(false);
    } catch (_) {
      // Still end the in-app session even if local storage cannot be updated.
    }
    if (!mounted) return;
    setState(() {
      signedIn = false;
      tab = 0;
      selectedDay = dateOnly(DateTime.now());
    });
  }

  void _openScannerFor(
    DateTime day, {
    String? meal,
    required int fromTab,
  }) {
    setState(() {
      scannerTargetDay = dateOnly(day);
      scannerTargetMeal = normalizeMealCategory(meal ?? defaultMealForNow());
      scannerTargetVersion++;
      _returnTabAfterLog = fromTab;
      tab = 1;
    });
  }

  void _addEntry(MealEntry entry) {
    setState(() {
      entries.insert(0, entry);
      selectedDay = dateOnly(entry.date);
      tab = _returnTabAfterLog == 2 ? 2 : 0;
      _returnTabAfterLog = 0;
    });
    _persistLog();
    _showSnack(
      'Food logged',
      duration: const Duration(seconds: 3),
      persist: false,
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () => _undoEntry(entry.id),
      ),
    );
  }

  void _updateEntry(MealEntry updated) {
    final index = entries.indexWhere((e) => e.id == updated.id);
    if (index == -1) return;
    setState(() {
      entries[index] = updated;
      selectedDay = dateOnly(updated.date);
    });
    _persistLog();
    _showSnack(
      'Entry updated',
      duration: const Duration(seconds: 3),
      persist: false,
    );
  }

  void _removeEntry(MealEntry entry) {
    final index = entries.indexWhere((e) => e.id == entry.id);
    if (index == -1) return;
    setState(() => entries.removeAt(index));
    _persistLog();
    _showSnack(
      'Removed ${entry.food.name}',
      duration: const Duration(seconds: 3),
      persist: false,
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () => _restoreEntry(entry, index),
      ),
    );
  }

  void _undoEntry(String entryId) {
    final index = entries.indexWhere((e) => e.id == entryId);
    if (index == -1) return;
    setState(() => entries.removeAt(index));
    _persistLog();
  }

  void _restoreEntry(MealEntry entry, int index) {
    if (entries.any((e) => e.id == entry.id)) return;
    setState(() {
      entries.insert(index > entries.length ? entries.length : index, entry);
    });
    _persistLog();
  }

  void _saveCustomFood(Food food) {
    final existingIndex = customFoods.indexWhere(
      (f) => normalizeFoodText(f.name) == normalizeFoodText(food.name),
    );
    setState(() {
      if (existingIndex >= 0) {
        customFoods[existingIndex] = food;
      } else {
        customFoods.insert(0, food);
      }
    });
    store.saveCustomFoods(customFoods).catchError((_) {});
  }

  Future<void> _persistLog() async {
    try {
      await store.saveLog(entries);
      storageWarningShown = false;
    } catch (_) {
      if (mounted && !storageWarningShown) {
        storageWarningShown = true;
        _showSnack(
          'Meal saved for this session, but this device’s storage could not be updated.',
        );
      }
    }
  }

  Future<void> _clearHistory() async {
    try {
      await store.clearLog();
    } catch (_) {
      if (!mounted) return;
      _showSnack('Could not clear meal history. Please try again.');
      return;
    }
    if (!mounted) return;
    setState(() => entries.clear());
    _showSnack('Meal history cleared', duration: const Duration(seconds: 3));
  }

  void _showSnack(
    String message, {
    SnackBarAction? action,
    Duration? duration,
    bool? persist,
  }) {
    final messenger = messengerKey.currentState;
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          action: action,
          duration: duration ?? const Duration(seconds: 3),
          persist: persist ?? false,
          dismissDirection: DismissDirection.horizontal,
        ),
      );
  }

  void _openEdit(BuildContext context, MealEntry entry) {
    openEditEntry(
      context,
      entry: entry,
      catalog: foodCatalog,
      customFoods: customFoods,
      recentFoods: _recentFoods,
      onUpdate: _updateEntry,
    );
  }

  List<Food> get _recentFoods {
    final seen = <String>{};
    final out = <Food>[];
    for (final entry in entries) {
      final key =
          '${normalizeFoodText(entry.food.name)}|${entry.food.source.name}';
      if (seen.add(key)) {
        out.add(entry.food);
        if (out.length >= 6) break;
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'MacroLens',
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: messengerKey,
        theme: appTheme,
        home: !sessionLoaded
            ? const _LoadingScreen()
            : signedIn
                ? !profileConfigured
                    ? ProfileEditorPage(
                        profile: profile,
                        isSetup: true,
                        onSave: _saveProfile,
                      )
                    : Builder(
                        builder: (navContext) => Scaffold(
                          body: SafeArea(
                            bottom: false,
                            child: IndexedStack(
                              index: tab,
                              children: [
                                TodayPage(
                                  day: selectedDay,
                                  entries: entries,
                                  profile: profile,
                                  onDay: (day) => setState(
                                    () => selectedDay = dateOnly(day),
                                  ),
                                  onAddFood: (day, {meal}) => _openScannerFor(
                                    day,
                                    meal: meal,
                                    fromTab: 0,
                                  ),
                                  onEdit: (entry) =>
                                      _openEdit(navContext, entry),
                                  onRemove: _removeEntry,
                                  onShowLog: () => setState(() => tab = 2),
                                ),
                                ScannerPage(
                                  targetDay: scannerTargetDay,
                                  targetMeal: scannerTargetMeal,
                                  targetVersion: scannerTargetVersion,
                                  catalog: foodCatalog,
                                  customFoods: customFoods,
                                  recentFoods: _recentFoods,
                                  scannerService: widget.scannerService,
                                  onAdd: _addEntry,
                                  onSaveCustomFood: _saveCustomFood,
                                ),
                                FoodLogPage(
                                  day: selectedDay,
                                  entries: entries,
                                  profile: profile,
                                  onDay: (day) => setState(
                                    () => selectedDay = dateOnly(day),
                                  ),
                                  onAddFood: (day, {meal}) => _openScannerFor(
                                    day,
                                    meal: meal,
                                    fromTab: 2,
                                  ),
                                  onEdit: (entry) =>
                                      _openEdit(navContext, entry),
                                  onRemove: _removeEntry,
                                ),
                                ProfilePage(
                                  profile: profile,
                                  onSaved: _saveProfile,
                                  onSignOut: _signOut,
                                  onClearHistory: _clearHistory,
                                  hasHistory: entries.isNotEmpty,
                                ),
                              ],
                            ),
                          ),
                          bottomNavigationBar: NavigationBar(
                            selectedIndex: tab,
                            onDestinationSelected: (index) {
                              setState(() {
                                if (index == 1 && tab != 1) {
                                  scannerTargetDay = selectedDay;
                                  scannerTargetMeal = defaultMealForNow();
                                  scannerTargetVersion++;
                                  _returnTabAfterLog = tab == 2 ? 2 : 0;
                                }
                                tab = index;
                              });
                            },
                            destinations: const [
                              NavigationDestination(
                                icon: Icon(Icons.home_outlined),
                                selectedIcon: Icon(Icons.home_rounded),
                                label: 'Today',
                              ),
                              NavigationDestination(
                                icon: Icon(Icons.document_scanner_outlined),
                                selectedIcon:
                                    Icon(Icons.document_scanner_rounded),
                                label: 'Scanner',
                              ),
                              NavigationDestination(
                                icon: Icon(Icons.restaurant_menu_outlined),
                                selectedIcon:
                                    Icon(Icons.restaurant_menu_rounded),
                                label: 'Food log',
                              ),
                              NavigationDestination(
                                icon: Icon(Icons.person_outline_rounded),
                                selectedIcon: Icon(Icons.person_rounded),
                                label: 'Profile',
                              ),
                            ],
                          ),
                        ),
                      )
                : LoginPage(onContinue: _continueDemo),
      );
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();

  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.center_focus_strong_rounded,
                color: AppColors.green,
                size: 44,
              ),
              SizedBox(height: 12),
              Text(
                'MacroLens',
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: 14),
              SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
            ],
          ),
        ),
      );
}
