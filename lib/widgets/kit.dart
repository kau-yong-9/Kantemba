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

/// A big, labelled, tappable tile — the main building block of Home and the
/// Sell steps. [highlight] makes it gold (the one main action on a screen).
class KTile extends StatelessWidget {
  final Object icon;
  final String label;
  final String? sublabel;
  final VoidCallback? onTap;
  final bool highlight;
  final double minHeight;
  final double iconSize;
  final Widget? badge;
  final Color? iconColor;

  const KTile({
    super.key,
    required this.icon,
    required this.label,
    this.sublabel,
    this.onTap,
    this.highlight = false,
    this.minHeight = 120,
    this.iconSize = 36,
    this.badge,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final bg = highlight ? KColors.gold : KColors.tile;
    final fg = highlight ? KColors.onGold : KColors.ink;
    // Sublabel uses ink on tiles: muted is below 4.5:1 there.
    final sub = highlight ? KColors.onGold : KColors.ink;
    return Semantics(
      button: true,
      label: sublabel == null ? label : '$label, $sublabel',
      excludeSemantics: true,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      KIcon(icon, size: iconSize, color: iconColor ?? (highlight ? KColors.onGold : KColors.icon)),
                      const SizedBox(height: 12),
                      Text(label, style: KText.tile.copyWith(color: fg)),
                      if (sublabel != null) ...[
                        const SizedBox(height: 2),
                        Text(sublabel!, style: KText.hint.copyWith(color: sub, fontFeatures: kTabular)),
                      ],
                    ],
                  ),
                ),
                if (badge != null) Positioned(top: 10, right: 10, child: badge!),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Round count shown on a tile, e.g. how many of an item are in the basket.
class KCountBadge extends StatelessWidget {
  final int count;
  const KCountBadge(this.count, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: KColors.header, borderRadius: BorderRadius.circular(17)),
      child: Text(
        '$count',
        style: const TextStyle(
          fontFamily: kFontFamily,
          color: KColors.headerText,
          fontWeight: FontWeight.w800,
          fontSize: 17,
          fontFeatures: kTabular,
        ),
      ),
    );
  }
}

/// The one gold button at the bottom of a screen, full width.
class KPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final Object? icon;
  const KPrimaryButton({super.key, required this.label, this.onPressed, this.icon});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 60,
      child: ElevatedButton(
        onPressed: onPressed,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              KIcon(icon!, size: 24, color: onPressed == null ? KColors.muted : KColors.onGold),
              const SizedBox(width: 10),
            ],
            Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
          ],
        ),
      ),
    );
  }
}

/// Pins its child (usually a [KPrimaryButton]) to the bottom of the screen,
/// above the system bar, with a hairline on top.
class KBottomBar extends StatelessWidget {
  final Widget child;
  const KBottomBar({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: KColors.background,
        border: Border(top: BorderSide(color: KColors.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 12), child: child),
      ),
    );
  }
}

/// Plain-words confirm dialog. Returns true when the person confirms.
Future<bool> kConfirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Keep it',
  bool destructive = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title, style: KText.title.copyWith(fontSize: 22)),
      content: Text(message, style: KText.body),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(cancelLabel)),
        ElevatedButton(
          style: destructive
              ? ElevatedButton.styleFrom(
                  backgroundColor: KColors.moneyOut, foregroundColor: Colors.white, minimumSize: const Size(64, 48))
              : ElevatedButton.styleFrom(minimumSize: const Size(64, 48)),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return ok ?? false;
}
