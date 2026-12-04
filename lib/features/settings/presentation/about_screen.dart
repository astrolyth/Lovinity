import 'package:flutter/material.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/widgets.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LovScaffold(
      title: 'About',
      child: ListView(
        children: [
          const SizedBox(height: LovSpace.lg),
          const Center(child: LovMark.emblem(size: 280)),
          const SizedBox(height: LovSpace.lg),
          const Center(child: LovWordmark(size: 30)),
          const SizedBox(height: LovSpace.lg),
          Text(
            'Together in every prayer',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: LovSpace.sm),
          Text(
            'Love · Loyalty · Lifelong · Link · Long distance',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: LovSpace.xxl),
        ],
      ),
    );
  }
}
