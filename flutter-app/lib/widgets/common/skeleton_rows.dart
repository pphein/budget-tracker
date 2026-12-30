import 'package:flutter/material.dart';

/// Animated gray placeholder rows shown while a list is loading —
/// equivalent to the original app's SkeletonRows.js.
class SkeletonRows extends StatelessWidget {
  final int count;
  const SkeletonRows({super.key, this.count = 5});

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).colorScheme.surfaceContainerHighest;
    return Column(
      children: List.generate(
        count,
        (i) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Container(
            height: 48,
            decoration: BoxDecoration(color: base, borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ),
    );
  }
}
