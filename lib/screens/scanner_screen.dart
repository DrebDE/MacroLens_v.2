import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../data/food_catalog.dart';
import '../models/food.dart';
import '../models/meal_entry.dart';
import '../models/portion_unit.dart';
import '../models/scan_estimate.dart';
import '../services/app_config.dart';
import '../services/image_preparer.dart';
import '../services/scanner_response_parser.dart';
import '../services/scanner_service.dart';
import '../theme/app_colors.dart';
import '../utils/date_utils.dart';
import '../utils/validators.dart';
import '../widgets/app_brand.dart';
import '../widgets/manual_entry_form.dart';
import '../widgets/photo_preview_card.dart';
import '../widgets/scan_error_card.dart';
import '../widgets/scan_review_card.dart';
import '../widgets/section_card.dart';
import 'food_picker_screen.dart';

/// Nouri photo-scanning and offline manual-entry tab.
class ScannerScreen extends StatefulWidget {
  const ScannerScreen({
    super.key,
    required this.onAdd,
    this.onSaveCustomFood,
    this.targetDay,
    this.targetMeal,
    this.targetVersion = 0,
    this.catalog,
    this.customFoods = const [],
    this.recentFoods = const [],
    this.scannerService,
    @visibleForTesting this.initialEstimate,
    @visibleForTesting this.initialFood,
    @visibleForTesting this.initialPhotoBytes,
    @visibleForTesting this.initialPhotoName,
    @visibleForTesting this.initialPhotoMime,
  });

  final ValueChanged<MealEntry> onAdd;
  final ValueChanged<Food>? onSaveCustomFood;
  final DateTime? targetDay;
  final String? targetMeal;
  final int targetVersion;
  final FoodCatalog? catalog;
  final List<Food> customFoods;
  final List<Food> recentFoods;

  final ScannerService? scannerService;
  final ScanEstimate? initialEstimate;
  final Food? initialFood;
  final Uint8List? initialPhotoBytes;
  final String? initialPhotoName;
  final String? initialPhotoMime;

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  final picker = ImagePicker();
  late final ScannerService scanner;
  late final bool _ownsScanner;
  final grams = TextEditingController(text: '150');

  Uint8List? photoBytes;
  String? photoName;
  String? photoMime;
  bool busy = false;
  bool slow = false;
  bool _logging = false;
  Timer? slowTimer;
  String? error;
  bool errorRetryable = true;
  ScannerErrorKind? errorKind;
  ScanEstimate? estimate;
  Food? aiEstimate;
  Food? selectedFood;
  late DateTime entryDay = dateOnly(widget.targetDay ?? DateTime.now());
  late String meal =
      normalizeMealCategory(widget.targetMeal ?? defaultMealForNow());
  PortionUnit unit = PortionUnit.grams;

  bool manualMode = false;
  ManualEntryMode manualEntryTab = ManualEntryMode.catalog;
  String manualPrefillName = '';

  @override
  void initState() {
    super.initState();
    _ownsScanner = widget.scannerService == null;
    scanner = widget.scannerService ?? AppConfig.createScannerService();
    photoBytes = widget.initialPhotoBytes;
    photoName = widget.initialPhotoName;
    photoMime = widget.initialPhotoMime;

    final initial = widget.initialEstimate;
    if (initial != null) {
      estimate = initial;
      aiEstimate = initial.aiFood;
      selectedFood = widget.initialFood ??
          preferredScanFood(
            initial,
            catalog: widget.catalog,
            customFoods: widget.customFoods,
          );
      grams.text = initial.portionGuessG.round().toString();
    }
  }

  @override
  void didUpdateWidget(covariant ScannerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.targetVersion != oldWidget.targetVersion) {
      setState(() {
        if (widget.targetDay != null) {
          entryDay = dateOnly(widget.targetDay!);
        }
        if (widget.targetMeal != null) {
          meal = normalizeMealCategory(widget.targetMeal);
        }
      });
    }
  }

  @override
  void dispose() {
    slowTimer?.cancel();
    grams.dispose();
    if (_ownsScanner) scanner.dispose();
    super.dispose();
  }

  void _setError(
    String message, {
    bool retryable = true,
    ScannerErrorKind kind = ScannerErrorKind.invalid,
  }) {
    if (!mounted) return;
    setState(() {
      error = message;
      errorRetryable = retryable;
      errorKind = kind;
    });
  }

  void _clearResult() {
    estimate = null;
    aiEstimate = null;
    selectedFood = null;
    error = null;
    errorKind = null;
  }

  Future<void> pick(ImageSource source) async {
    if (busy) return;
    try {
      final file = await picker.pickImage(
        source: source,
        imageQuality: 84,
        maxWidth: 1600,
        maxHeight: 1600,
      );
      if (file == null) return;
      final rawBytes = await file.readAsBytes();
      final prepared = await prepareImageForUpload(
        bytes: rawBytes,
        filename: file.name,
      );
      if (!mounted) return;
      setState(() {
        manualMode = false;
        photoBytes = prepared.bytes;
        photoName = prepared.filename;
        photoMime = prepared.mimeType;
        grams.text = '150';
        unit = PortionUnit.grams;
        _clearResult();
      });
    } on ScannerException catch (exception) {
      _setError(
        exception.message,
        retryable: exception.retryable,
        kind: exception.kind,
      );
    } catch (_) {
      _setError(
        'Could not open the camera or photo library. Check the app permission and try again, or add the food manually.',
        retryable: true,
        kind: ScannerErrorKind.unavailable,
      );
    }
  }

  void removePhoto() {
    if (busy) return;
    setState(() {
      photoBytes = null;
      photoName = null;
      photoMime = null;
      _clearResult();
    });
  }

  Future<void> analyze() async {
    final bytes = photoBytes;
    final mime = photoMime;
    if (bytes == null || mime == null || busy) return;
    setState(() {
      busy = true;
      slow = false;
      _clearResult();
    });
    slowTimer?.cancel();
    slowTimer = Timer(const Duration(seconds: 7), () {
      if (mounted && busy) setState(() => slow = true);
    });
    try {
      final result = await scanner.analyze(
        bytes: bytes,
        filename: photoName ?? 'food.jpg',
        mimeType: mime,
      );
      if (!mounted) return;
      setState(() {
        estimate = result;
        aiEstimate = result.aiFood;
        selectedFood = preferredScanFood(
          result,
          catalog: widget.catalog,
          customFoods: widget.customFoods,
        );
        unit = PortionUnit.grams;
        grams.text = result.portionGuessG.round().toString();
        error = null;
        errorKind = null;
      });
    } on ScannerException catch (exception) {
      _setError(
        exception.message,
        retryable: exception.retryable,
        kind: exception.kind,
      );
    } catch (_) {
      _setError(
        'Nouri could not complete the scan. Check your connection and try again, or add the food manually.',
        retryable: true,
        kind: ScannerErrorKind.network,
      );
    } finally {
      slowTimer?.cancel();
      if (mounted) {
        setState(() {
          busy = false;
          slow = false;
        });
      }
    }
  }

  double? enteredGrams() {
    final value = parseNumericInput(grams.text);
    if (value == null || !value.isFinite || value <= 0) return null;
    final converted = unit.toGrams(value);
    if (!converted.isFinite || converted < 1 || converted > maxPortionGrams) {
      return null;
    }
    return converted;
  }

  void setQuickAmount(double gramsValue) {
    setState(() => grams.text = unit.formatGrams(gramsValue));
  }

  Future<void> chooseFood() async {
    if (estimate == null) return;
    final result = await Navigator.of(context).push<FoodPickerResult>(
      MaterialPageRoute<FoodPickerResult>(
        fullscreenDialog: true,
        builder: (_) => FoodPickerScreen(
          catalog: widget.catalog,
          customFoods: widget.customFoods,
          recentFoods: widget.recentFoods,
          aiEstimate: aiEstimate,
          selected: selectedFood,
          allowEnterFromLabel: true,
        ),
      ),
    );
    if (result == null || !mounted) return;
    if (result.enterCustom) {
      openManualEntry(
        mode: ManualEntryMode.custom,
        prefillName: estimate?.foodName ?? '',
      );
      return;
    }
    if (result.food == null) return;
    setState(() => selectedFood = result.food);
  }

  Future<void> _pickEntryDay() async {
    final picked = await pickDay(context, entryDay);
    if (picked == null || !mounted) return;
    setState(() => entryDay = dateOnly(picked));
  }

  void logScannedFood() {
    if (_logging) return;
    final food = selectedFood;
    final amountGrams = enteredGrams();
    if (food == null) {
      _snack('Choose a catalog food or Nouri’s estimate.');
      return;
    }
    if (amountGrams == null) {
      _snack('Enter an amount from 1 to 5,000 grams.');
      return;
    }
    _logging = true;
    final entry = MealEntry(
      food: food,
      grams: amountGrams,
      category: meal,
      date: entryDateForDay(entryDay),
    );
    setState(() {
      photoBytes = null;
      photoName = null;
      photoMime = null;
      grams.text = '150';
      unit = PortionUnit.grams;
      _clearResult();
    });
    widget.onAdd(entry);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _logging = false;
    });
  }

  void _handleManualLog(MealEntry entry) {
    setState(() => manualMode = false);
    widget.onAdd(entry);
  }

  void openManualEntry({
    ManualEntryMode mode = ManualEntryMode.catalog,
    String prefillName = '',
  }) {
    setState(() {
      manualMode = true;
      manualEntryTab = mode;
      manualPrefillName = prefillName;
    });
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final configError = scanner.configurationError;
    final showConfirmation =
        !manualMode && estimate != null && selectedFood != null;
    final amountGrams = enteredGrams();

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 26),
      children: [
        const AppBrand(),
        const SizedBox(height: 16),
        Text(
          manualMode ? 'Enter food manually' : 'Scan food',
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 25,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          manualMode
              ? 'Choose from the offline food catalog or enter nutrition from a package label.'
              : 'Take a photo or choose one. Nouri will estimate the food and portion.',
          style: const TextStyle(
            color: AppColors.muted,
            fontSize: 12,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 10),
        TargetContextPill(
          day: entryDay,
          meal: meal,
          onTapDate: _pickEntryDay,
        ),
        const SizedBox(height: 12),
        AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 240),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: manualMode
              ? Column(
                  key: const ValueKey<String>('manual-mode'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => setState(() => manualMode = false),
                        icon: const Icon(Icons.camera_alt_outlined, size: 18),
                        label: const Text('Back to Nouri photo scan'),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    ManualEntryForm(
                      day: entryDay,
                      initialMeal: meal,
                      initialMode: manualEntryTab,
                      initialCustomName: manualPrefillName,
                      catalog: widget.catalog,
                      customFoods: widget.customFoods,
                      recentFoods: widget.recentFoods,
                      onSaveCustomFood: widget.onSaveCustomFood,
                      onDayChanged: (day) => setState(() => entryDay = day),
                      onMealChanged: (value) => setState(() => meal = value),
                      onLog: _handleManualLog,
                    ),
                  ],
                )
              : Column(
                  key: const ValueKey<String>('scan-mode'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const InfoNote(
                      icon: Icons.restaurant_outlined,
                      text: 'Nouri scans food and drinks only.',
                    ),
                    const SizedBox(height: 14),
                    PhotoPreviewCard(bytes: photoBytes, scanning: busy),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed:
                                busy ? null : () => pick(ImageSource.camera),
                            icon:
                                const Icon(Icons.camera_alt_outlined, size: 19),
                            label: const Text(
                              'Camera',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed:
                                busy ? null : () => pick(ImageSource.gallery),
                            icon: const Icon(
                              Icons.photo_library_outlined,
                              size: 19,
                            ),
                            label: const Text(
                              'Gallery',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (photoBytes != null)
                      Align(
                        alignment: Alignment.center,
                        child: TextButton.icon(
                          onPressed: busy ? null : removePhoto,
                          icon:
                              const Icon(Icons.delete_outline_rounded, size: 18),
                          label: const Text('Remove photo'),
                        ),
                      ),
                    const SizedBox(height: 4),
                    SizedBox(
                      height: 50,
                      child: FilledButton.icon(
                        onPressed:
                            photoBytes != null && !busy && configError == null
                                ? analyze
                                : null,
                        icon: busy
                            ? const SizedBox.square(
                                dimension: 19,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.auto_awesome_rounded, size: 19),
                        label: Text(
                          busy ? 'Nouri is looking…' : 'Scan with Nouri',
                        ),
                      ),
                    ),
                    if (busy) ...[
                      const SizedBox(height: 10),
                      SectionCard(
                        color: AppColors.paleGreen,
                        padding: const EdgeInsets.all(13),
                        child: Row(
                          children: [
                            const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                slow
                                    ? 'The free scanner can take up to a minute to wake up. Nouri is still working on this photo.'
                                    : 'Nouri is analyzing the photo. This can take a moment if the scanner was asleep.',
                                style: const TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 11,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (configError != null) ...[
                      const SizedBox(height: 10),
                      InfoNote(
                        icon: Icons.cloud_off_outlined,
                        text: configError,
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => openManualEntry(),
                          icon: const Icon(Icons.edit_note_rounded, size: 19),
                          label: const Text('Add food manually'),
                        ),
                      ),
                    ],
                    if (error != null) ...[
                      const SizedBox(height: 12),
                      ScanErrorCard(
                        message: error!,
                        kind: errorKind ?? ScannerErrorKind.invalid,
                        retryable: errorRetryable,
                        hasPhoto: photoBytes != null,
                        onRetry: analyze,
                        onRetake: () => pick(ImageSource.camera),
                        onEnterFromLabel: () =>
                            openManualEntry(mode: ManualEntryMode.custom),
                        onManualEntry: () => openManualEntry(),
                      ),
                    ],
                    AnimatedSwitcher(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 300),
                      switchInCurve: Curves.easeOutCubic,
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0, 0.04),
                            end: Offset.zero,
                          ).animate(animation),
                          child: child,
                        ),
                      ),
                      child: showConfirmation
                          ? Padding(
                              key: ValueKey<String>(
                                'confirm_${estimate!.foodName}_${estimate!.portionGuessG}',
                              ),
                              padding: const EdgeInsets.only(top: 16),
                              child: ScanReviewCard(
                                estimate: estimate!,
                                selectedFood: selectedFood!,
                                amountController: grams,
                                unit: unit,
                                meal: meal,
                                amountGrams: amountGrams,
                                logging: _logging,
                                onChooseFood: chooseFood,
                                onEnterFromLabel: () => openManualEntry(
                                  mode: ManualEntryMode.custom,
                                  prefillName: selectedFood!.name,
                                ),
                                onAmountChanged: (_) => setState(() {}),
                                onUnitChanged: (value) {
                                  final parsed = parseNumericInput(grams.text);
                                  setState(() {
                                    if (parsed != null && parsed > 0) {
                                      grams.text = value.formatGrams(
                                        unit.toGrams(parsed),
                                      );
                                    }
                                    unit = value;
                                  });
                                },
                                onQuickAmount: setQuickAmount,
                                onMealChanged: (value) =>
                                    setState(() => meal = value),
                                onLog: logScannedFood,
                              ),
                            )
                          : const SizedBox.shrink(
                              key: ValueKey<String>('no-confirm'),
                            ),
                    ),
                    const SizedBox(height: 10),
                    if (!showConfirmation &&
                        configError == null &&
                        error == null)
                      Center(
                        child: TextButton.icon(
                          onPressed: () => openManualEntry(),
                          icon: const Icon(Icons.edit_note_rounded, size: 18),
                          label: const Text('Add food manually'),
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 4),
      ],
    );
  }
}
