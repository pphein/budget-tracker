import 'dart:math';

import 'package:flutter/material.dart';

import '../../models/app_settings.dart';

/// PIN length used throughout the lock/setup flow — mirrors PIN_LENGTH in
/// the original app's src/utils/pin.js.
const int kPinLength = 6;

const List<String> _orderedDigits = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0'];

/// Numeric PIN-entry keypad: title, progress dots, inline error, a 3x4 grid
/// of digit keys (plus a blank corner and backspace), and an optional
/// subtitle. Distinct from widgets/common/num_pad.dart, which is for amount
/// entry.
///
/// When [keypadLayout] is [KeypadLayout.randomized] the digit positions are
/// shuffled once per mount (not per keystroke) — resists shoulder-surfing,
/// matches PinPad.js.
class PinPad extends StatefulWidget {
  final String digits;
  final ValueChanged<String> onKey;
  final bool shake;
  final String? error;
  final String? title;
  final String? subtitle;
  final bool disabled;
  final KeypadLayout keypadLayout;

  const PinPad({
    super.key,
    required this.digits,
    required this.onKey,
    this.shake = false,
    this.error,
    this.title,
    this.subtitle,
    this.disabled = false,
    this.keypadLayout = KeypadLayout.ordered,
  });

  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> with SingleTickerProviderStateMixin {
  late final List<String> _keys;
  late final AnimationController _shakeController;

  @override
  void initState() {
    super.initState();
    final order = widget.keypadLayout == KeypadLayout.randomized
        ? (List<String>.from(_orderedDigits)..shuffle(Random.secure()))
        : _orderedDigits;
    _keys = [...order.sublist(0, 9), '', order[9], 'del'];
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
  }

  @override
  void didUpdateWidget(covariant PinPad oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.shake && !oldWidget.shake) {
      _shakeController.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _shakeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasError = widget.error != null && widget.error!.isNotEmpty;

    return Opacity(
      opacity: widget.disabled ? 0.5 : 1,
      child: IgnorePointer(
        ignoring: widget.disabled,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.title != null && widget.title!.isNotEmpty) ...[
              Text(
                widget.title!,
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
            ],
            AnimatedBuilder(
              animation: _shakeController,
              builder: (context, child) {
                final t = _shakeController.value;
                final dx = sin(t * pi * 6) * 8 * (1 - t);
                return Transform.translate(offset: Offset(dx, 0), child: child);
              },
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(kPinLength, (i) {
                  final filled = i < widget.digits.length;
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: filled ? theme.colorScheme.primary : Colors.transparent,
                      border: Border.all(
                        color: filled ? theme.colorScheme.primary : theme.colorScheme.outline,
                        width: 2,
                      ),
                    ),
                  );
                }),
              ),
            ),
            SizedBox(
              height: 24,
              child: Center(
                child: hasError
                    ? Text(
                        widget.error!,
                        style: TextStyle(
                          color: theme.colorScheme.error,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                        textAlign: TextAlign.center,
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: 260,
              child: GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.35,
                children: _keys.map((key) {
                  if (key.isEmpty) return const SizedBox.shrink();
                  return _PinKey(
                    label: key,
                    onTap: widget.disabled ? null : () => widget.onKey(key),
                  );
                }).toList(),
              ),
            ),
            if (widget.subtitle != null && widget.subtitle!.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                widget.subtitle!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PinKey extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;

  const _PinKey({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDel = label == 'del';
    return Material(
      color: isDel ? theme.colorScheme.surfaceContainerHighest : theme.colorScheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Center(
          child: isDel
              ? Icon(Icons.backspace_outlined, size: 22, color: theme.colorScheme.onSurfaceVariant)
              : Text(
                  label,
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
                ),
        ),
      ),
    );
  }
}
