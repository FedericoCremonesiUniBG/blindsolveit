import 'package:flutter/material.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';

/// Il corpo di una schermata: sta fuori dalle zone del sistema (barra di
/// navigazione, tacca) ed è largo al più [AppSpacing.contentMaxWidth], al
/// centro dello spazio.
///
/// Ogni schermata lo mette dentro il suo `Scaffold`, così su uno schermo largo
/// tutte si allargano allo stesso modo. I margini e lo scorrimento restano a
/// chi sta dentro: qui ci sono solo la larghezza e le zone libere.
class ScreenBody extends StatelessWidget {
  const ScreenBody({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppSpacing.contentMaxWidth,
          ),
          child: child,
        ),
      ),
    );
  }
}
