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
///
/// For a pick-one choice, pass [selected]: the chosen tile turns gold, gets
/// a check mark (so the choice never relies on colour alone) and is
/// announced as selected.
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
  final bool? selected;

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
    this.selected,
  });

  @override
  Widget build(BuildContext context) {
    final highlight = this.highlight || selected == true;
    final badge = this.badge ??
        (selected == true ? const KIcon(PhosphorIconsDuotone.checkCircle, size: 28, color: KColors.onGold) : null);
    final bg = highlight ? KColors.gold : KColors.tile;
    final fg = highlight ? KColors.onGold : KColors.ink;
    // Sublabel uses ink on tiles: muted is below 4.5:1 there.
    final sub = highlight ? KColors.onGold : KColors.ink;
    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      label: sublabel == null ? label : '$label, $sublabel',
      // excludeSemantics drops the InkWell's tap action, so pass it here
      // or a screen reader can't press the tile.
      onTap: onTap,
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
                if (badge != null) Positioned(top: 10, right: 10, child: badge),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A white card row with a hairline border: list rows, search results,
/// history entries. Tappable when [onTap] is given.
class KCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double minHeight;
  final EdgeInsetsGeometry padding;
  const KCard({
    super.key,
    required this.child,
    this.onTap,
    this.minHeight = 64,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
  });

  @override
  Widget build(BuildContext context) {
    final box = Container(
      constraints: BoxConstraints(minHeight: minHeight),
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: KColors.hairline),
      ),
      child: child,
    );
    return Material(
      color: KColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: onTap == null ? box : InkWell(borderRadius: BorderRadius.circular(16), onTap: onTap, child: box),
    );
  }
}

/// "K" in front of an amount box. Unlike `prefixText` it shows even while
/// the box is empty, so people can see the box wants kwacha.
/// Same style as the amount typed after it, so the two line up.
final kMoneyPrefix = Padding(
  padding: const EdgeInsets.only(left: 16, right: 6),
  child: Text('K', style: KText.money(size: 28, color: KColors.muted)),
);
const kMoneyPrefixConstraints = BoxConstraints(minWidth: 0, minHeight: 48);

/// A small section heading inside a screen ("You bought", "Today").
class KSectionLabel extends StatelessWidget {
  final String text;
  const KSectionLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 8),
        child: Semantics(header: true, child: Text(text, style: KText.tile)),
      );
}

/// A question with a text box under it. The question stays readable while
/// typing and is what a screen reader says for the box.
class KField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? error;
  final TextInputType? keyboardType;
  final TextCapitalization capitalization;
  final ValueChanged<String>? onChanged;
  const KField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.error,
    this.keyboardType,
    this.capitalization = TextCapitalization.none,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(child: Text(label, style: KText.tile.copyWith(fontSize: 17))),
        const SizedBox(height: 8),
        Semantics(
          label: label,
          child: TextField(
            controller: controller,
            keyboardType: keyboardType,
            textCapitalization: capitalization,
            style: KText.body.copyWith(fontSize: 18),
            onChanged: onChanged,
            decoration: InputDecoration(helperText: hint, errorText: error, errorMaxLines: 3),
          ),
        ),
      ],
    );
  }
}

/// A small pick-one button, e.g. "This week". The chosen one is dark green
/// with a check mark, and is announced as selected.
class KChoice extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const KChoice({super.key, required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: selected ? KColors.header : KColors.tile,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selected) ...[
                  const KIcon(PhosphorIconsBold.check, color: KColors.headerText, size: 16),
                  const SizedBox(width: 6),
                ],
                Text(
                  label,
                  style: KText.body.copyWith(
                    fontWeight: FontWeight.w700,
                    color: selected ? KColors.headerText : KColors.ink,
                  ),
                ),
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
