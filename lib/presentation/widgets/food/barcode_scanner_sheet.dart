import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:sique/domain/models/food_models.dart';
import 'package:sique/domain/models/recipe_models.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/providers/plate_staging_provider.dart';
import 'package:sique/presentation/providers/recipes_providers.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/food/barcode_reticle_overlay.dart';
import 'package:sique/presentation/widgets/food/nutrition_label_ocr_sheet.dart';
import 'package:sique/presentation/widgets/sique_sheet_grabber.dart';
import 'package:sique/presentation/widgets/sique_sheet_helper.dart';

/// Offline-first Barcode Scanner modal sheet using `mobile_scanner` + local
/// SQLite `barcode_cache` + lazy OpenFoodFacts fallback + manual code input.
class BarcodeScannerSheet extends ConsumerStatefulWidget {
  const BarcodeScannerSheet({
    super.key,
    required this.mealType,
    required this.loggedAt,
    this.stageMode = false,
  });

  final MealType mealType;
  final DateTime loggedAt;
  final bool stageMode;

  static Future<void> show(
    BuildContext context, {
    required MealType mealType,
    required DateTime loggedAt,
    bool stageMode = false,
  }) {
    return showSiqueSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => BarcodeScannerSheet(
        mealType: mealType,
        loggedAt: loggedAt,
        stageMode: stageMode,
      ),
    );
  }

  @override
  ConsumerState<BarcodeScannerSheet> createState() =>
      _BarcodeScannerSheetState();
}

class _BarcodeScannerSheetState extends ConsumerState<BarcodeScannerSheet> {
  final MobileScannerController _scannerController = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  final TextEditingController _manualCodeCtrl = TextEditingController();

  bool _isLookingUp = false;
  bool _torchOn = false;
  String? _lastScannedCode;
  BarcodeFoodProduct? _resolvedProduct;
  String? _statusMessage;
  bool _statusIsError = false;

  @override
  void dispose() {
    _scannerController.dispose();
    _manualCodeCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleBarcode(String rawCode) async {
    final code = rawCode.trim();
    if (code.isEmpty || _isLookingUp || code == _lastScannedCode) return;

    setState(() {
      _lastScannedCode = code;
      _isLookingUp = true;
      _statusMessage = null;
      _resolvedProduct = null;
    });

    try {
      final product = await ref
          .read(openFoodFactsServiceProvider)
          .lookupBarcode(code);
      if (!mounted) return;

      setState(() {
        _isLookingUp = false;
        _resolvedProduct = product;
        if (product == null) {
          _lastScannedCode = null;
          _statusIsError = true;
          AppSounds.errorKnock();
          _statusMessage =
              'Barcode "$code" not found offline or in OpenFoodFacts.';
        } else {
          _statusIsError = false;
          AppFeedback.playPair(
            haptic: SiqueHaptic.success,
            sound: SiqueSound.barcodeLock,
          );
        }
      });
    } catch (_) {
      if (!mounted) return;
      AppSounds.errorKnock();
      setState(() {
        _isLookingUp = false;
        _lastScannedCode = null;
        _statusIsError = true;
        _statusMessage =
            'Unable to reach OpenFoodFacts. Try scanning a nutrition label instead.';
      });
    }
  }

  void _logProduct(
    BarcodeFoodProduct product, {
    required bool stageOnly,
    double quantity = 1.0,
  }) {
    final foodItem = product.toFoodItem();
    final defaultUnit = foodItem.defaultPortionUnit;
    final safeQty = quantity.clamp(0.25, 20.0);
    if (stageOnly) {
      ref
          .read(plateStagingProvider.notifier)
          .addItem(
            foodItem,
            unit: defaultUnit,
            quantity: safeQty,
            oilModifier: OilModifier.none,
          );
      AppHaptics.mediumImpact();
      Navigator.of(context).pop();
      return;
    }

    ref
        .read(dailyFoodLogsProvider.notifier)
        .addEntry(
          food: foodItem,
          portionUnit: defaultUnit,
          quantity: safeQty,
          mealType: widget.mealType,
          oilModifier: OilModifier.none,
          loggedAt: widget.loggedAt,
        );
    AppFeedback.playPair(
      haptic: SiqueHaptic.success,
      sound: SiqueSound.logFood,
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.viewInsetsOf(context);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: context.sc.cardSurface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: context.sc.cardBorder, width: 0.8),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 10, 16, 16 + viewInsets.bottom),
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SiqueSheetGrabber(margin: EdgeInsets.only(bottom: 10)),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Scan Packaged Food',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: context.sc.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: _torchOn ? 'Turn off flash' : 'Turn on flash',
                        icon: Icon(
                          _torchOn
                              ? Icons.flash_on_rounded
                              : Icons.flash_off_rounded,
                          color: _torchOn
                              ? context.sc.carbs
                              : context.sc.textSecondary,
                        ),
                        onPressed: () async {
                          if (!_scannerController.value.isRunning) return;
                          try {
                            await _scannerController.toggleTorch();
                            if (mounted) {
                              setState(() => _torchOn = !_torchOn);
                            }
                          } catch (_) {
                            // Safe no-op if device camera lacks torch or failed initialization
                          }
                        },
                      ),
                      IconButton(
                        tooltip: 'Close scanner',
                        icon: Icon(
                          Icons.close_rounded,
                          color: context.sc.textSecondary,
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: AppRadii.lgBorderRadius,
                    child: SizedBox(
                      height: 185,
                      width: double.infinity,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          MobileScanner(
                            controller: _scannerController,
                            onDetect: (capture) {
                              for (final barcode in capture.barcodes) {
                                final raw = barcode.rawValue;
                                if (raw != null && raw.trim().isNotEmpty) {
                                  _handleBarcode(raw);
                                  break;
                                }
                              }
                            },
                            errorBuilder: (context, error) {
                              final msg = switch (error.errorCode) {
                                MobileScannerErrorCode.permissionDenied =>
                                  'Camera permission is required to scan barcodes. Allow access in settings or enter the code below.',
                                MobileScannerErrorCode.unsupported =>
                                  'Camera scanning is unavailable on this device. Enter the barcode manually below.',
                                _ =>
                                  'Camera could not start. Retry or enter the barcode manually below.',
                              };
                              return Container(
                                color: context.sc.cardElevated,
                                alignment: Alignment.center,
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.videocam_off_outlined,
                                      size: 28,
                                      color: context.sc.textSecondary,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      msg,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: context.sc.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    TextButton.icon(
                                      onPressed: () =>
                                          _scannerController.start(),
                                      icon: const Icon(
                                        Icons.refresh_rounded,
                                        size: 16,
                                      ),
                                      label: const Text('Retry Camera'),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                          ValueListenableBuilder<MobileScannerState>(
                            valueListenable: _scannerController,
                            builder: (context, scannerState, _) {
                              if (scannerState.error != null) {
                                return const SizedBox.shrink();
                              }
                              return BarcodeReticleOverlay(
                                detected: _resolvedProduct != null,
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _manualCodeCtrl,
                          keyboardType: TextInputType.number,
                          maxLines: 1,
                          maxLength: 18,
                          style: TextStyle(
                            color: context.sc.textPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                          decoration: InputDecoration(
                            counterText: '',
                            hintText: 'Or type EAN / UPC (e.g. 8901262010016)',
                            hintStyle: TextStyle(
                              fontSize: 12,
                              color: context.sc.textMuted,
                            ),
                            filled: true,
                            fillColor: context.sc.cardElevated,
                            suffixIcon:
                                ValueListenableBuilder<TextEditingValue>(
                                  valueListenable: _manualCodeCtrl,
                                  builder: (context, value, _) {
                                    if (value.text.isEmpty) {
                                      return const SizedBox.shrink();
                                    }
                                    return IconButton(
                                      tooltip: 'Clear barcode',
                                      icon: Icon(
                                        Icons.clear_rounded,
                                        size: 18,
                                        color: context.sc.textSecondary,
                                      ),
                                      onPressed: () {
                                        setState(() {
                                          _manualCodeCtrl.clear();
                                          _lastScannedCode = null;
                                          _statusMessage = null;
                                          _statusIsError = false;
                                        });
                                      },
                                    );
                                  },
                                ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: AppRadii.mdBorderRadius,
                              borderSide: BorderSide(
                                color: context.sc.cardBorder,
                              ),
                            ),
                          ),
                          onSubmitted: _handleBarcode,
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: _isLookingUp
                            ? null
                            : () {
                                _lastScannedCode = null;
                                _handleBarcode(_manualCodeCtrl.text);
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: context.sc.buttonBackground,
                          foregroundColor: context.sc.buttonText,
                        ),
                        child: const Text('Lookup'),
                      ),
                    ],
                  ),
                  if (_isLookingUp) ...[
                    const SizedBox(height: 14),
                    const Center(child: CircularProgressIndicator()),
                  ],
                  if (_statusMessage != null) ...[
                    const SizedBox(height: 12),
                    Semantics(
                      container: true,
                      liveRegion: true,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            _statusIsError
                                ? Icons.error_outline_rounded
                                : Icons.check_circle_outline_rounded,
                            size: 16,
                            color: _statusIsError
                                ? context.sc.errorText
                                : context.sc.success,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _statusMessage!,
                              style: TextStyle(
                                fontSize: 12,
                                color: _statusIsError
                                    ? context.sc.errorText
                                    : context.sc.success,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await _scannerController.stop();
                      if (!context.mounted) return;
                      await NutritionLabelOcrSheet.show(
                        context,
                        barcode: _manualCodeCtrl.text.trim(),
                        onParsed: (product) {
                          if (!mounted) return;
                          if (product.barcode.trim().isNotEmpty) {
                            ref
                                .read(databaseProvider)
                                .barcodeDao
                                .upsertProduct(product);
                          }
                          setState(() {
                            _resolvedProduct = product;
                            _statusIsError = false;
                            _statusMessage =
                                'Parsed via Label OCR${product.barcode.trim().isNotEmpty ? ' & saved locally' : ''}';
                          });
                        },
                      );
                      if (mounted && _resolvedProduct == null) {
                        unawaited(_scannerController.start());
                      }
                    },
                    icon: const Icon(Icons.document_scanner_outlined, size: 18),
                    label: const Text('Scan / Paste Nutrition Label (OCR)'),
                  ),
                  if (_resolvedProduct != null) ...[
                    const SizedBox(height: 12),
                    _ResolvedProductCard(
                      product: _resolvedProduct!,
                      stageMode: widget.stageMode,
                      onStage: (qty) => _logProduct(
                        _resolvedProduct!,
                        stageOnly: true,
                        quantity: qty,
                      ),
                      onLog: (qty) => _logProduct(
                        _resolvedProduct!,
                        stageOnly: false,
                        quantity: qty,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ResolvedProductCard extends StatefulWidget {
  const _ResolvedProductCard({
    required this.product,
    required this.stageMode,
    required this.onStage,
    required this.onLog,
  });

  final BarcodeFoodProduct product;
  final bool stageMode;
  final ValueChanged<double> onStage;
  final ValueChanged<double> onLog;

  @override
  State<_ResolvedProductCard> createState() => _ResolvedProductCardState();
}

class _ResolvedProductCardState extends State<_ResolvedProductCard> {
  double _servings = 1.0;

  @override
  void didUpdateWidget(covariant _ResolvedProductCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.product.barcode != widget.product.barcode) {
      _servings = 1.0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final food = widget.product.toFoodItem();
    final nutrition = food.calculateNutrition(
      quantity: _servings,
      unit: food.defaultPortionUnit,
    );
    final qtyLabel = _servings == _servings.roundToDouble()
        ? _servings.round().toString()
        : _servings.toStringAsFixed(1);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.sc.surface,
        borderRadius: AppRadii.lgBorderRadius,
        border: Border.all(
          color: context.sc.activeBlue.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.product.displayTitle,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: context.sc.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$qtyLabel ${_servings == 1.0 ? 'Serving' : 'Servings'} (${(widget.product.servingSizeG * _servings).toStringAsFixed(0)}g) · ${nutrition.calories.round()} kcal · ${nutrition.protein.toStringAsFixed(1)}P / ${nutrition.carbs.toStringAsFixed(1)}C / ${nutrition.fat.toStringAsFixed(1)}F',
            style: TextStyle(
              fontSize: 12,
              color: context.sc.textSecondary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final preset in const [0.5, 1.0, 1.5, 2.0]) ...[
                Expanded(
                  child: ChoiceChip(
                    label: Text(
                      '${preset == preset.roundToDouble() ? preset.round() : preset}×',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _servings == preset
                            ? context.sc.buttonText
                            : context.sc.textSecondary,
                      ),
                    ),
                    selected: _servings == preset,
                    selectedColor: context.sc.buttonBackground,
                    backgroundColor: context.sc.cardElevated,
                    showCheckmark: false,
                    onSelected: (_) {
                      AppHaptics.selectionClick();
                      setState(() => _servings = preset);
                    },
                  ),
                ),
                if (preset != 2.0) const SizedBox(width: 6),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => widget.onStage(_servings),
                  child: const Text('Add to Plate'),
                ),
              ),
              if (!widget.stageMode) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => widget.onLog(_servings),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: context.sc.buttonBackground,
                      foregroundColor: context.sc.buttonText,
                    ),
                    child: const Text('Log Now'),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
