import 'package:flutter/material.dart';
import 'package:sique/presentation/theme/app_theme.dart';

/// Safe arithmetic expression evaluator supporting +, -, *, / for inline
/// serving math (e.g., "150*2", "300/3", "100+50").
class SiqueMathEvaluator {
  const SiqueMathEvaluator._();

  static double? evaluate(String raw) {
    final cleaned = raw.replaceAll(' ', '').replaceAll(',', '.').trim();
    if (cleaned.isEmpty) return null;
    final direct = double.tryParse(cleaned);
    if (direct != null) return direct.isFinite ? direct : null;
    try {
      final parser = _Parser(cleaned);
      final val = parser.parseExpression();
      if (!parser.isAtEnd || val.isNaN || val.isInfinite) return null;
      return val;
    } catch (_) {
      return null;
    }
  }
}

class _Parser {
  _Parser(this.input);
  final String input;
  int pos = 0;

  bool get isAtEnd => pos >= input.length;

  double parseExpression() {
    var left = parseTerm();
    while (!isAtEnd && (input[pos] == '+' || input[pos] == '-')) {
      final op = input[pos++];
      final right = parseTerm();
      left = op == '+' ? left + right : left - right;
    }
    return left;
  }

  double parseTerm() {
    var left = parseFactor();
    while (!isAtEnd && (input[pos] == '*' || input[pos] == '/')) {
      final op = input[pos++];
      final right = parseFactor();
      if (op == '*') {
        left *= right;
      } else {
        if (right == 0) return double.nan;
        left /= right;
      }
    }
    return left;
  }

  double parseFactor() {
    if (!isAtEnd && input[pos] == '-') {
      pos++;
      return -parseFactor();
    }
    final start = pos;
    while (!isAtEnd &&
        ((input.codeUnitAt(pos) >= 48 && input.codeUnitAt(pos) <= 57) ||
            input[pos] == '.')) {
      pos++;
    }
    if (start == pos) throw const FormatException('Expected number');
    final parsed = double.tryParse(input.substring(start, pos));
    if (parsed == null || !parsed.isFinite) {
      throw const FormatException('Invalid number');
    }
    return parsed;
  }
}

/// Compact inline math operator bar (+, -, *, /) and unit pills for serving inputs.
class SiqueMathKeyboardBar extends StatelessWidget {
  const SiqueMathKeyboardBar({
    super.key,
    required this.controller,
    required this.onEvaluated,
    this.units = const ['g', 'ml', 'serving', 'cup'],
    this.selectedUnit,
    this.onUnitSelected,
  });

  final TextEditingController controller;
  final ValueChanged<double> onEvaluated;
  final List<String> units;
  final String? selectedUnit;
  final ValueChanged<String>? onUnitSelected;

  void _append(String token) {
    AppHaptics.selectionClick();
    final next = '${controller.text}$token';
    controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    final val = SiqueMathEvaluator.evaluate(next);
    if (val != null && val > 0 && val <= 100000) {
      onEvaluated(val);
    }
  }

  static String _semanticUnit(String unit) => switch (unit) {
        'g' => 'grams',
        'ml' => 'milliliters',
        _ => unit,
      };

  void _solve() {
    final trimmed = controller.text.trim();
    if (trimmed.isEmpty) return;
    final val = SiqueMathEvaluator.evaluate(trimmed);
    if (val != null && val > 0 && val <= 100000) {
      AppHaptics.selectionClick();
      final formatted =
          val % 1 == 0 ? val.toInt().toString() : val.toStringAsFixed(1);
      controller.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
      onEvaluated(val);
    } else {
      AppHaptics.warningFeedback();
      AppSounds.errorKnock();
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final op in const [
            ('+', 'Add'),
            ('-', 'Subtract'),
            ('*', 'Multiply'),
            ('/', 'Divide'),
            ('=', 'Calculate'),
          ])
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Semantics(
                button: true,
                label: op.$2,
                excludeSemantics: true,
                onTap: () => op.$1 == '=' ? _solve() : _append(op.$1),
                child: ActionChip(
                  label: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: 24,
                      minHeight: 28,
                    ),
                    child: Center(
                      child: Text(
                        op.$1,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: context.sc.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  backgroundColor: op.$1 == '='
                      ? context.sc.activeBlue.withValues(alpha: 0.25)
                      : context.sc.cardElevated,
                  side: BorderSide(color: context.sc.cardBorder),
                  onPressed: () => op.$1 == '=' ? _solve() : _append(op.$1),
                ),
              ),
            ),
          if (onUnitSelected != null)
            for (final u in units)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Semantics(
                  button: true,
                  selected: selectedUnit == u,
                  label: _semanticUnit(u),
                  excludeSemantics: true,
                  onTap: () {
                    final callback = onUnitSelected;
                    if (callback != null && u != selectedUnit) {
                      AppHaptics.selectionClick();
                      callback(u);
                    }
                  },
                  child: ChoiceChip(
                    label: Text(u, style: const TextStyle(fontSize: 11)),
                    selected: selectedUnit == u,
                    onSelected: (selected) {
                      final callback = onUnitSelected;
                      if (selected && callback != null && u != selectedUnit) {
                        AppHaptics.selectionClick();
                        callback(u);
                      }
                    },
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
