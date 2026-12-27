import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/ui/theme/app_colors.dart';
import '../../../../generated/l10n/app_localizations.dart';
import '../../../cart/data/cart_models.dart' show maxCartLineQuantity;

/// Bitta savat qatoridagi eng katta miqdor — server bilan bir xil (999).
const maxShashlikQuantity = maxCartLineQuantity;

/// One inline integer editor. The caller owns the last valid draft; incomplete
/// typing never becomes a cart mutation or a fabricated zero total.
class ShashlikQuantityPicker extends StatefulWidget {
  const ShashlikQuantityPicker({
    super.key,
    required this.quantity,
    required this.quantityLabel,
    required this.onChanged,
    required this.onScrollingChanged,
    this.onValidityChanged,
    this.unitLabel,
    this.enabled = true,
    this.horizontal = true,
    this.maxQuantity = maxShashlikQuantity,
    this.maxQuantityMessage,
  });
  final int quantity;
  final String quantityLabel;
  final String? unitLabel;
  final ValueChanged<int> onChanged;
  final ValueChanged<bool> onScrollingChanged;
  final ValueChanged<bool>? onValidityChanged;
  final bool enabled, horizontal;

  /// Shu qator uchun eng katta miqdor (masalan, go'sht og'irligi chegarasi);
  /// [maxShashlikQuantity] dan oshmaydi.
  final int maxQuantity;

  /// [maxQuantity] dan oshganda ko'rsatiladigan sabab. `null` — umumiy
  /// "1 dan N gacha" matni.
  final String? maxQuantityMessage;
  @override
  State<ShashlikQuantityPicker> createState() => _ShashlikQuantityPickerState();
}

class _ShashlikQuantityPickerState extends State<ShashlikQuantityPicker> {
  late final TextEditingController _text;
  final _focus = FocusNode();
  bool _valid = true;
  bool _overLimit = false;

  int get _max => math.min(widget.maxQuantity, maxShashlikQuantity);

  /// Maydondagi joriy son (xato bo'lsa ham) — tugmalar shunga tayanadi.
  /// Ilgari ular oxirgi TO'G'RI qiymatga qarardi: 15 kg yozilganda "+" yoqiq
  /// qolib, bosilsa 1 → 2 ga sakrardi.
  int get _current => int.tryParse(_text.text) ?? widget.quantity;
  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: '${widget.quantity}');
  }

  @override
  void didUpdateWidget(covariant ShashlikQuantityPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.quantity != widget.quantity &&
        _text.text != '${widget.quantity}') {
      _text.value = TextEditingValue(
        text: '${widget.quantity}',
        selection: TextSelection.collapsed(offset: '${widget.quantity}'.length),
      );
      _valid = true;
      _overLimit = false;
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _change(String raw) {
    final parsed = RegExp(r'^[0-9]{1,6}$').hasMatch(raw)
        ? int.tryParse(raw)
        : null;
    final positive = parsed != null && parsed >= 1;
    final overLimit = positive && parsed > _max;
    final valid = positive && !overLimit;
    setState(() {
      _valid = valid;
      _overLimit = overLimit;
    });
    widget.onValidityChanged?.call(valid);
    if (valid) widget.onChanged(parsed);
  }

  void _step(int value) {
    if (!widget.enabled || value < 1 || value > _max) return;
    _text.text = '$value';
    _change('$value');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            IconButton.outlined(
              key: const ValueKey('shashlik-selector-minus'),
              tooltip: l10n.cartDecreaseQuantity,
              onPressed: widget.enabled && _current > 1
                  ? () => _step(math.min(_current - 1, _max))
                  : null,
              style: IconButton.styleFrom(minimumSize: const Size.square(48)),
              icon: const Icon(Icons.remove),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                key: const ValueKey('shashlik-quantity-input'),
                controller: _text,
                focusNode: _focus,
                enabled: widget.enabled,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.lightTextPrimary,
                ),
                onTap: () => _text.selection = TextSelection(
                  baseOffset: 0,
                  extentOffset: _text.text.length,
                ),
                onChanged: _change,
                onSubmitted: (_) {
                  if (_valid) _focus.unfocus();
                },
                decoration: InputDecoration(
                  labelText: l10n.shashlikQuantity,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              key: const ValueKey('shashlik-selector-plus'),
              tooltip: l10n.cartIncreaseQuantity,
              onPressed: widget.enabled && _current < _max
                  ? () => _step(math.max(_current + 1, 1))
                  : null,
              style: IconButton.styleFrom(
                minimumSize: const Size.square(48),
                backgroundColor: Theme.of(context).colorScheme.primary,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          widget.unitLabel ?? widget.quantityLabel,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.lightTextSecondary),
        ),
        if (!_valid)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _overLimit && widget.maxQuantityMessage != null
                  ? widget.maxQuantityMessage!
                  : l10n.shashlikQuantityInvalid(
                      _max >= 1 ? _max : maxShashlikQuantity,
                    ),
              key: const ValueKey('shashlik-quantity-error'),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
    );
  }
}
