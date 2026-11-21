import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../catalog.dart';
import '../models.dart';
import '../scanner_service.dart';
import '../theme.dart';
import '../ui/common.dart';
import '../ui/portion_guide.dart';
import 'food_picker_page.dart';
import 'manual_add_page.dart';

class ScannerPage extends StatefulWidget {
  const ScannerPage({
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
  State<ScannerPage> createState() => _ScannerPageState();
}

class _ScannerPageState extends State<ScannerPage> {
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
  double? portionLow;
  double? portionHigh;
  double? portionGuess;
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
      portionLow = initial.portionLowG;
      portionHigh = initial.portionHighG;
      portionGuess = initial.portionGuessG;
      grams.text = initial.portionGuessG.round().toString();
    }
  }

  @override
  void didUpdateWidget(covariant ScannerPage oldWidget) {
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
    portionLow = null;
    portionHigh = null;
    portionGuess = null;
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
      error = null;
      errorKind = null;
      estimate = null;
      aiEstimate = null;
      selectedFood = null;
      portionLow = null;
      portionHigh = null;
      portionGuess = null;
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
        portionLow = result.portionLowG;
        portionHigh = result.portionHighG;
        portionGuess = result.portionGuessG;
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
    final value = double.tryParse(grams.text.trim().replaceAll(',', '.'));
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
        builder: (_) => FoodPickerPage(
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
        _TargetContextPill(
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
                    _PhotoPreview(bytes: photoBytes, scanning: busy),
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
                      _buildErrorCard(),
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
                              child: _buildConfirmation(context, amountGrams),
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

  Widget _buildErrorCard() {
    final kind = errorKind ?? ScannerErrorKind.invalid;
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
                  error!,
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
              if (errorRetryable && photoBytes != null)
                OutlinedButton.icon(
                  onPressed: analyze,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Try again'),
                ),
              if (kind == ScannerErrorKind.packaged)
                FilledButton.icon(
                  onPressed: () =>
                      openManualEntry(mode: ManualEntryMode.custom),
                  icon: const Icon(Icons.receipt_long_outlined, size: 18),
                  label: const Text('Enter from label'),
                ),
              if (showRetake)
                OutlinedButton.icon(
                  onPressed: () => pick(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_outlined, size: 18),
                  label: const Text('Retake photo'),
                ),
              OutlinedButton.icon(
                onPressed: () => openManualEntry(),
                icon: const Icon(Icons.edit_note_rounded, size: 18),
                label: const Text('Add food manually'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildConfirmation(BuildContext context, double? amountGrams) {
    final selected = selectedFood!;
    final low = portionLow;
    final high = portionHigh;
    final guess = portionGuess;
    final amount = amountGrams ?? 0;
    final sourceText = switch (selected.source) {
      FoodSource.aiEstimate => 'Estimated by Nouri (no catalog match)',
      FoodSource.custom => 'Your custom food',
      FoodSource.catalog => 'Matched from local food catalog',
    };
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Review scan',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              SourceTag(selected.source),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            selected.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            sourceText,
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 10.5,
            ),
          ),
          if (guess != null && low != null && high != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: AppColors.lime.withValues(alpha: .75),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'About ${unit.formatGrams(guess)} ${unit.symbol}',
                    style: const TextStyle(
                      color: AppColors.deepGreen,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Likely range: ${formatPortionRange(low, high, unit)}. Adjust to match what you ate.',
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 11,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (estimate?.isPackaged == true) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => openManualEntry(
                mode: ManualEntryMode.custom,
                prefillName: selected.name,
              ),
              icon: const Icon(Icons.receipt_long_outlined, size: 18),
              label: const Text('Enter nutrition from package label'),
            ),
          ],
          const SizedBox(height: 13),
          const Text(
            'Food',
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Material(
            color: AppColors.paleGreen,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              onTap: chooseFood,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Change food',
                            style: TextStyle(
                              color: AppColors.ink,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            selected.source == FoodSource.aiEstimate
                                ? 'Search the catalog, enter from a label, or keep Nouri’s estimate.'
                                : 'Search the catalog, enter from a label, or use Nouri’s estimate.',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 10.5,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.green,
                      size: 20,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 13),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Estimated portion',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              PortionGuideButton(
                onTap: () => showPortionGuide(
                  context,
                  unit: unit,
                  onPickGrams: setQuickAmount,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          PortionUnitFields(
            controller: grams,
            unit: unit,
            unitFieldKey: ValueKey<String>('scan_unit_${unit.name}'),
            amountLabel: 'Portion',
            onAmountChanged: (_) => setState(() {}),
            onUnitChanged: (value) {
              final parsed = double.tryParse(
                grams.text.trim().replaceAll(',', '.'),
              );
              setState(() {
                if (parsed != null && parsed > 0) {
                  grams.text = value.formatGrams(unit.toGrams(parsed));
                }
                unit = value;
              });
            },
          ),
          if (low != null && high != null) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _PortionChip(
                  label: 'Low ${unit.formatGrams(low)} ${unit.symbol}',
                  onTap: () => setQuickAmount(low),
                ),
                if (guess != null)
                  _PortionChip(
                    label: 'About ${unit.formatGrams(guess)} ${unit.symbol}',
                    onTap: () => setQuickAmount(guess),
                    emphasized: true,
                  ),
                _PortionChip(
                  label: 'High ${unit.formatGrams(high)} ${unit.symbol}',
                  onTap: () => setQuickAmount(high),
                ),
              ],
            ),
          ],
          const SizedBox(height: 13),
          DropdownButtonFormField<String>(
            key: ValueKey<String>(meal),
            initialValue: meal,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Meal',
              prefixIcon: Icon(Icons.schedule_rounded),
            ),
            items: mealCategories
                .map(
                  (category) => DropdownMenuItem<String>(
                    value: category,
                    child: Text(category),
                  ),
                )
                .toList(),
            onChanged: (value) => setState(() => meal = value ?? meal),
          ),
          const SizedBox(height: 12),
          Text(
            amount > 0 ? 'Nutrition for ${formatGrams(amount)}' : 'Nutrition',
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 7),
          if (amount > 0 && amount <= maxPortionGrams)
            NutritionTiles(food: selected, grams: amount)
          else
            const InfoNote(
              icon: Icons.straighten_rounded,
              text: 'Enter a valid portion to see calories and macros.',
            ),
          const SizedBox(height: 9),
          const Text(
            'Portions and nutrition are estimates. Adjust the food or amount before logging.',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 10.5,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 11),
          SizedBox(
            width: double.infinity,
            height: 49,
            child: FilledButton.icon(
              onPressed: _logging ? null : logScannedFood,
              icon: const Icon(Icons.playlist_add_check_rounded),
              label: const Text('Log food'),
            ),
          ),
        ],
      ),
    );
  }
}

class _TargetContextPill extends StatelessWidget {
  const _TargetContextPill({
    required this.day,
    required this.meal,
    required this.onTapDate,
  });

  final DateTime day;
  final String meal;
  final VoidCallback onTapDate;

  @override
  Widget build(BuildContext context) {
    final label = isToday(day)
        ? 'Logging for Today · $meal'
        : 'Logging for ${friendlyDayLabel(day)} · $meal';
    return Material(
      color: isToday(day) ? Colors.white : AppColors.lime,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTapDate,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isToday(day) ? AppColors.border : AppColors.green,
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.calendar_today_outlined,
                size: 15,
                color: isToday(day) ? AppColors.green : AppColors.deepGreen,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isToday(day) ? AppColors.ink : AppColors.deepGreen,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Text(
                'Change',
                style: TextStyle(
                  color: AppColors.green,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhotoPreview extends StatelessWidget {
  const _PhotoPreview({required this.bytes, this.scanning = false});

  final Uint8List? bytes;
  final bool scanning;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        height: 238,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: const Color(0xFFEEF5ED),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: scanning ? AppColors.green : AppColors.border,
            width: scanning ? 1.8 : 1,
          ),
        ),
        child: bytes == null
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.camera_alt_rounded,
                        size: 44,
                        color: AppColors.green,
                      ),
                      SizedBox(height: 9),
                      Text(
                        'Take a photo or upload food',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.ink,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'One food or one mixed dish per scan',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.muted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            : Stack(
                fit: StackFit.expand,
                children: [
                  Image.memory(bytes!, fit: BoxFit.cover),
                  if (scanning) const _ScanBeamOverlay(),
                  Positioned(
                    top: 9,
                    right: 9,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: (scanning ? AppColors.deepGreen : Colors.black)
                            .withValues(alpha: .68),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        scanning ? 'Nouri scanning' : 'Selected photo',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      );
}

class _ScanBeamOverlay extends StatefulWidget {
  const _ScanBeamOverlay();

  @override
  State<_ScanBeamOverlay> createState() => _ScanBeamOverlayState();
}

class _ScanBeamOverlayState extends State<_ScanBeamOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: LayoutBuilder(
          builder: (context, constraints) => Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: AppColors.deepGreen.withValues(alpha: 0.16)),
              AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final y = 12 + _controller.value * (constraints.maxHeight - 24);
                  return Stack(
                    children: [
                      Positioned(
                        left: 0,
                        right: 0,
                        top: (y - 24).clamp(0.0, constraints.maxHeight),
                        height: 48,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                AppColors.green.withValues(alpha: 0.0),
                                AppColors.lime.withValues(alpha: 0.45),
                                AppColors.green.withValues(alpha: 0.0),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 12,
                        right: 12,
                        top: y,
                        height: 2.5,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: AppColors.lime,
                            borderRadius: BorderRadius.circular(2),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.green.withValues(alpha: 0.85),
                                blurRadius: 10,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 10,
                child: Center(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.deepGreen.withValues(alpha: 0.82),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          color: AppColors.lime,
                          size: 13,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'Estimating food and portion…',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}

class _PortionChip extends StatelessWidget {
  const _PortionChip({
    required this.label,
    required this.onTap,
    this.emphasized = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool emphasized;

  @override
  Widget build(BuildContext context) => ActionChip(
        onPressed: onTap,
        label: Text(label),
        labelStyle: TextStyle(
          color: emphasized ? AppColors.deepGreen : AppColors.muted,
          fontSize: 10.5,
          fontWeight: emphasized ? FontWeight.w700 : FontWeight.w500,
        ),
        backgroundColor: emphasized ? AppColors.lime : Colors.white,
        side: BorderSide(
          color: emphasized ? AppColors.green : AppColors.border,
        ),
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 4),
      );
}
