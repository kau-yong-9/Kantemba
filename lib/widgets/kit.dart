import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../theme.dart';

export 'package:phosphoricons_flutter/phosphoricons_flutter.dart'
    show PhosphorIconsDuotone, PhosphorIconsBold, PhosphorDuotoneIconData;

/// Shared building blocks for the redesign: icons, big tiles and buttons.
///
/// Every icon in the app is a Phosphor duotone icon drawn through [KIcon],
/// so size and colour stay consistent. Use only the `PhosphorIconsDuotone.*`
/// constants — they are `const`, which keeps release-build icon
/// tree-shaking working. Exception: tiny symbols with no shape to fill
/// (plus, minus, caret arrows) use `PhosphorIconsBold.*`, because their
/// duotone fill draws an odd square behind them. (Package: phosphoricons_flutter; the original
/// phosphor_flutter no longer compiles on current Flutter.)
class KIcon extends StatelessWidget {
  /// A `PhosphorIconsDuotone.*` constant, or any plain [IconData].
  final Object icon;
  final double size;
  final Color color;

  /// Spoken by TalkBack. Leave null when a text label sits next to the icon.
  final String? semanticLabel;

  const KIcon(
    this.icon, {
    super.key,
    this.size = 26,
    this.color = KColors.icon,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    return PhosphorIcon(
      icon,
      size: size,
      color: color,
      // Default duotone fill is 20%; 25% reads better on the light tiles.
      duotoneSecondaryOpacity: 0.25,
      semanticLabel: semanticLabel,
    );
  }
}
