import 'package:flutter/material.dart';

/// Opens a bottom-sheet numeric keypad (1-9, 0, ., backspace) and resolves
/// with the entered amount as a string, or null if dismissed. Caps at 2
/// decimal places; a leading "0" is replaced rather than prefixed.
Future<String?> showNumPad(BuildContext context, {String initialValue = ''}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => _NumPadSheet(initialValue: initialValue),
  );
}

class _NumPadSheet extends StatefulWidget {
  final String initialValue;
  const _NumPadSheet({required this.initialValue});

  @override
  State<_NumPadSheet> createState() => _NumPadSheetState();
}

class _NumPadSheetState extends State<_NumPadSheet> {
  late String _value = widget.initialValue;

  void _tap(String digit) {
    setState(() {
      if (digit == '.') {
        if (!_value.contains('.')) _value = _value.isEmpty ? '0.' : '$_value.';
        return;
      }
      if (_value.contains('.')) {
        final decimals = _value.split('.').last;
        if (decimals.length >= 2) return;
      }
      _value = (_value == '0') ? digit : '$_value$digit';
    });
  }

  void _backspace() {
    setState(() {
      if (_value.isNotEmpty) _value = _value.substring(0, _value.length - 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '.', '0', '⌫'];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _value.isEmpty ? '0' : _value,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1.6,
              children: keys.map((k) {
                return TextButton(
                  onPressed: () => k == '⌫' ? _backspace() : _tap(k),
                  child: Text(k, style: const TextStyle(fontSize: 22)),
                );
              }).toList(),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).pop(_value),
                child: const Text('Done'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
