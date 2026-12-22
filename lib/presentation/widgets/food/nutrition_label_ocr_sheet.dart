import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sique/domain/models/recipe_models.dart';
import 'package:sique/domain/services/nutrition_label_ocr_parser.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_sheet_grabber.dart';
import 'package:sique/presentation/widgets/sique_sheet_helper.dart';

/// Bottom sheet allowing users to parse FSSAI/FDA nutrition labels offline
/// when a barcode is missing from OpenFoodFacts or local cache.
class NutritionLabelOcrSheet extends StatefulWidget {
  const NutritionLabelOcrSheet({
    super.key,
    required this.barcode,
    required this.onParsed,
  });

  final String barcode;
  final ValueChanged<BarcodeFoodProduct> onParsed;

  static Future<void> show(
    BuildContext context, {
    required String barcode,
    required ValueChanged<BarcodeFoodProduct> onParsed,
  }) {
    return showSiqueSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.sc.cardSurface,
      constraints: const BoxConstraints(maxWidth: 640),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) =>
          NutritionLabelOcrSheet(barcode: barcode, onParsed: onParsed),
    );
  }

  @override
  State<NutritionLabelOcrSheet> createState() => _NutritionLabelOcrSheetState();
}

class _NutritionLabelOcrSheetState extends State<NutritionLabelOcrSheet> {
  final _nameCtrl = TextEditingController();
  final _rawCtrl = TextEditingController();
  ParsedNutritionLabel? _preview;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _rawCtrl.dispose();
    super.dispose();
  }

  void _parse() {
    final raw = _rawCtrl.text.trim();
    if (raw.isEmpty) {
      setState(() => _preview = null);
      return;
    }
    final name = _nameCtrl.text.trim().isEmpty
        ? 'Packaged Item (${widget.barcode})'
        : _nameCtrl.text.trim();
    final parsed = NutritionLabelOcrParser.parse(
      raw,
      fallbackName: name,
    );
    final hasAnyNutrition = parsed != null &&
        (parsed.caloriesPer100g > 0 ||
            parsed.proteinPer100g > 0 ||
            parsed.carbsPer100g > 0 ||
            parsed.fatPer100g > 0);
    setState(() {
      _preview = hasAnyNutrition ? parsed : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final hasParseError = _rawCtrl.text.trim().isNotEmpty && _preview == null;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: bottom),
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SiqueSheetGrabber(margin: EdgeInsets.only(bottom: 10)),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Nutrition Label Parser (FSSAI / FDA)',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: context.sc.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(
                        Icons.close_rounded,
                        color: context.sc.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _nameCtrl,
                  inputFormatters: [LengthLimitingTextInputFormatter(80)],
                  decoration: const InputDecoration(labelText: 'Product Name'),
                  onChanged: (_) => _parse(),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _rawCtrl,
                  maxLines: 4,
                  maxLength: 4000,
                  decoration: const InputDecoration(
                    labelText: 'Paste or type label text',
                    hintText:
                        'e.g. Per 100g: Energy 380 kcal, Protein 24g, Carbohydrate 42g, Total Fat 11g, Fiber 6g',
                  ),
                  onChanged: (_) => _parse(),
                ),
                if (hasParseError) ...[
                  const SizedBox(height: 8),
                  Semantics(
                    container: true,
                    liveRegion: true,
                    child: Text(
                      'Could not find calories or macros. Include values like "Energy 250 kcal, Protein 12g".',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: context.sc.errorText,
                      ),
                    ),
                  ),
                ],
                if (_preview != null) ...[
                  const SizedBox(height: 10),
                  Semantics(
                    container: true,
                    liveRegion: true,
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: context.sc.cardElevated,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Per 100g: ${_preview!.caloriesPer100g.round()} kcal · ${_preview!.proteinPer100g.toStringAsFixed(1)}g P · ${_preview!.carbsPer100g.toStringAsFixed(1)}g C · ${_preview!.fatPer100g.toStringAsFixed(1)}g F',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: context.sc.activeBlueText,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: _preview == null
                      ? null
                      : () {
                          final code = widget.barcode.isEmpty
                              ? 'ocr_${clock.now().millisecondsSinceEpoch}'
                              : widget.barcode;
                          widget.onParsed(_preview!.toBarcodeProduct(code));
                          Navigator.of(context).pop();
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: context.sc.accent,
                    foregroundColor: context.sc.buttonText,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: const Text('Save & Log Product'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
