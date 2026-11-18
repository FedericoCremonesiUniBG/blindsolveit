import 'package:flutter/material.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';
import 'package:blindsolveit/frameworks_drivers/ui/copy_button.dart';

/// Lo scramble della solve, sotto la vista 3D e prima delle mosse, con
/// l'icona che lo copia negli appunti.
class ReviewScrambleView extends StatelessWidget {
  const ReviewScrambleView({required this.scramble, super.key});

  /// Lo scramble, con le mosse separate da uno spazio.
  final String scramble;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                AppStrings.reviewScrambleTitle,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            CopyButton(
              key: const ValueKey('review-copy-scramble'),
              tooltip: AppStrings.reviewCopyScramble,
              textOf: () => scramble,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.small / 2),
        Text(
          scramble,
          key: const ValueKey('review-scramble'),
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      ],
    );
  }
}
