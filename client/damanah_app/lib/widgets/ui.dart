import 'package:material_ui/material_ui.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../i18n/i18n.dart';

export '../theme/app_theme.dart';
export '../theme/tokens.dart';

// ---------------------------------------------------------------------------
// Motion
// ---------------------------------------------------------------------------

/// One entrance: fade + small rise, staggered by [index] (capped at 6).
/// Uses FadeTransition/SlideTransition only, so it stays on the compositor.
class FadeRise extends StatefulWidget {
  const FadeRise({super.key, required this.child, this.index = 0});
  final Widget child;
  final int index;

  @override
  State<FadeRise> createState() => _FadeRiseState();
}

class _FadeRiseState extends State<FadeRise> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: DMotion.enter);
  late final Animation<double> _a = CurvedAnimation(parent: _c, curve: DMotion.curve);

  @override
  void initState() {
    super.initState();
    final delay = DMotion.stagger * widget.index.clamp(0, 6);
    if (delay == Duration.zero) {
      _c.forward();
    } else {
      Future.delayed(delay, () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _a,
      child: AnimatedBuilder(
        animation: _a,
        child: widget.child,
        builder: (_, child) => Transform.translate(
          offset: Offset(0, DMotion.rise * (1 - _a.value)),
          child: child,
        ),
      ),
    );
  }
}

/// Tiny scale-down while pressed. No ripple, no glow.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap, this.onLongPress});
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTapCancel: enabled ? () => _set(false) : null,
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        child: AnimatedScale(
          scale: _down ? DMotion.pressScale : 1,
          duration: DMotion.fast,
          curve: DMotion.curve,
          child: widget.child,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Surfaces
// ---------------------------------------------------------------------------

/// Card: surface step + hairline. Depth never comes from shadows on dark.
class DCard extends StatelessWidget {
  const DCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(DSpace.x5),
    this.onTap,
    this.color = DColors.card,
    this.radius = DRadius.card,
    this.borderColor = DColors.hairline,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color color;
  final double radius;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final box = DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor),
      ),
      child: Padding(padding: padding, child: child),
    );
    return onTap == null ? box : Pressable(onTap: onTap, child: box);
  }
}

/// Section title with an optional quiet action on the right.
class DSectionHeader extends StatelessWidget {
  const DSectionHeader(this.title, {super.key, this.action, this.onAction, this.trailing});
  final String title;
  final String? action;
  final VoidCallback? onAction;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: DSpace.x3),
      child: Row(
        children: [
          Expanded(child: Text(title, style: DText.heading.copyWith(fontSize: 16))),
          if (trailing != null) trailing!,
          if (action != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(minimumSize: const Size(0, 32), padding: const EdgeInsets.symmetric(horizontal: DSpace.x2)),
              child: Text(action!),
            ),
        ],
      ),
    );
  }
}

/// Page title block used at the top of list pages.
class DPageTitle extends StatelessWidget {
  const DPageTitle(this.title, {super.key, this.subtitle});
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: DText.title),
        if (subtitle != null) ...[
          const SizedBox(height: DSpace.x1),
          Text(subtitle!, style: DText.secondary),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Signature: the dimension line  ├──── 12.40 m ────┤
// ---------------------------------------------------------------------------

class DimensionLine extends StatelessWidget {
  const DimensionLine({super.key, this.label, this.color = DColors.textMuted});
  final String? label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final line = Expanded(
      child: CustomPaint(
        size: const Size(double.infinity, 9),
        painter: _TickPainter(color),
      ),
    );
    if (label == null) {
      return SizedBox(height: 9, child: Row(children: [line]));
    }
    return Row(
      children: [
        line,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: DSpace.x2),
          child: Text(label!, style: DText.meta.copyWith(color: color)),
        ),
        Expanded(
          child: Transform.flip(
            flipX: true,
            child: CustomPaint(size: const Size(double.infinity, 9), painter: _TickPainter(color)),
          ),
        ),
      ],
    );
  }
}

class _TickPainter extends CustomPainter {
  _TickPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color.withValues(alpha: 0.6)
      ..strokeWidth = 1;
    final y = size.height / 2;
    canvas.drawLine(Offset(0, 0), Offset(0, size.height), p);
    canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
  }

  @override
  bool shouldRepaint(_TickPainter old) => old.color != color;
}

// ---------------------------------------------------------------------------
// Figures, status, rows
// ---------------------------------------------------------------------------

/// A labelled figure: label, big mono number, optional unit and note.
class DFigure extends StatelessWidget {
  const DFigure({
    super.key,
    required this.label,
    required this.value,
    this.unit,
    this.note,
    this.large = false,
    this.accent = false,
  });
  final String label;
  final String value;
  final String? unit;
  final String? note;
  final bool large;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final style = (large ? DText.figureXL : DText.figure).copyWith(color: accent ? DColors.accent : DColors.text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: DText.caption),
        const SizedBox(height: DSpace.x2),
        LayoutBuilder(builder: (context, c) {
          // Inside a Row without Expanded the width is unbounded; Flexible would throw there.
          final valueText = Text(value, style: style, maxLines: 1, overflow: TextOverflow.ellipsis);
          return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            c.hasBoundedWidth ? Flexible(child: valueText) : valueText,
            if (unit != null) ...[
              const SizedBox(width: DSpace.x1),
              Text(unit!, style: DText.meta),
            ],
          ],
        );
        }),
        if (note != null) ...[
          const SizedBox(height: DSpace.x1),
          Text(note!, style: DText.caption),
        ],
      ],
    );
  }
}

/// Project / offer / contract status: a small dot and quiet text.
class DStatus extends StatelessWidget {
  const DStatus(this.status, {super.key});
  final String status;

  static Color colorOf(String s) {
    switch (s.toLowerCase()) {
      case 'open':
      case 'active':
      case 'pending':
        return DColors.accent;
      case 'in_progress':
        return DColors.info;
      case 'completed':
      case 'accepted':
      case 'verified':
        return DColors.positive;
      case 'cancelled':
      case 'rejected':
        return DColors.negative;
      default:
        return DColors.textMuted;
    }
  }

  static String labelOf(String s) {
    switch (s.toLowerCase()) {
      case 'in_progress':
        return tr('In progress');
      case 'draft':
        return tr('Draft');
      case 'open':
        return tr('Open for offers');
      case 'completed':
        return tr('Completed');
      case 'cancelled':
        return tr('Cancelled');
      case 'pending':
        return tr('Pending');
      case 'accepted':
        return tr('Accepted');
      case 'rejected':
        return tr('Rejected');
      case 'active':
        return tr('Active');
      case 'verified':
        return tr('Verified');
      case 'none':
        return tr('Not submitted');
      default:
        if (s.isEmpty) return '';
        return s[0].toUpperCase() + s.substring(1).replaceAll('_', ' ');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = colorOf(status);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 6, height: 6, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(labelOf(status), style: DText.label.copyWith(fontSize: 12, color: DColors.textSecondary)),
      ],
    );
  }
}

/// Label on the left, value on the right; values align in one column.
class DInfoRow extends StatelessWidget {
  const DInfoRow(this.label, this.value, {super.key, this.mono = false});
  final String label;
  final String value;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DSpace.x2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: DText.secondary)),
          const SizedBox(width: DSpace.x4),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: mono ? DText.figureSmall : DText.body.copyWith(fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }
}

class DDivider extends StatelessWidget {
  const DDivider({super.key, this.space = DSpace.x4});
  final double space;
  @override
  Widget build(BuildContext context) =>
      Padding(padding: EdgeInsets.symmetric(vertical: space), child: const Divider(height: 1, thickness: 1));
}

/// Icon in a small raised square, for list leading slots.
class DIconBox extends StatelessWidget {
  const DIconBox(this.icon, {super.key, this.size = 40, this.color = DColors.textSecondary});
  final IconData icon;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: DColors.raised,
        borderRadius: BorderRadius.circular(DRadius.control),
        border: Border.all(color: DColors.hairline),
      ),
      child: Icon(icon, size: 18, color: color),
    );
  }
}

/// Avatar: network image or initials on a raised surface.
class DAvatar extends StatelessWidget {
  const DAvatar({super.key, required this.name, this.imageUrl, this.size = 40});
  final String name;
  final String? imageUrl;
  final double size;

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    return (parts.first.characters.first + parts.last.characters.first).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final url = imageUrl ?? '';
    return ClipRRect(
      borderRadius: BorderRadius.circular(size / 2),
      child: Container(
        width: size,
        height: size,
        color: DColors.raised,
        alignment: Alignment.center,
        child: url.startsWith('http')
            ? Image.network(
                url,
                width: size,
                height: size,
                fit: BoxFit.cover,
                cacheWidth: (size * 3).round(),
                errorBuilder: (context, error, stack) => Text(_initials, style: DText.label.copyWith(color: DColors.text)),
              )
            : Text(_initials, style: DText.label.copyWith(color: DColors.text, fontSize: size * 0.34)),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Buttons
// ---------------------------------------------------------------------------

/// Full-width primary action with an inline loading state.
class DPrimaryButton extends StatelessWidget {
  const DPrimaryButton({super.key, required this.label, this.onPressed, this.loading = false, this.icon});
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        onPressed: loading ? null : onPressed,
        child: AnimatedSwitcher(
          duration: DMotion.fast,
          child: loading
              ? const SizedBox(
                  key: ValueKey('l'),
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: DColors.textSecondary),
                )
              : Row(
                  key: const ValueKey('t'),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: DSpace.x2)],
                    Text(label),
                  ],
                ),
        ),
      ),
    );
  }
}

class DSecondaryButton extends StatelessWidget {
  const DSecondaryButton({super.key, required this.label, this.onPressed, this.icon, this.danger = false});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final fg = danger ? DColors.negative : DColors.text;
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: fg,
          side: BorderSide(color: danger ? DColors.negative.withValues(alpha: 0.4) : DColors.hairlineStrong),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: DSpace.x2)],
            Text(label),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// States
// ---------------------------------------------------------------------------

class DLoading extends StatelessWidget {
  const DLoading({super.key});
  @override
  Widget build(BuildContext context) => const Center(
        child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)),
      );
}

class DEmptyState extends StatelessWidget {
  const DEmptyState({super.key, required this.icon, required this.title, this.message, this.action, this.onAction});
  final IconData icon;
  final String title;
  final String? message;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(DSpace.x8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DIconBox(icon, size: 48),
            const SizedBox(height: DSpace.x4),
            Text(title, style: DText.bodyStrong, textAlign: TextAlign.center),
            if (message != null) ...[
              const SizedBox(height: DSpace.x1),
              Text(message!, style: DText.secondary, textAlign: TextAlign.center),
            ],
            if (action != null) ...[
              const SizedBox(height: DSpace.x5),
              FilledButton(onPressed: onAction, child: Text(action!)),
            ],
          ],
        ),
      ),
    );
  }
}

class DErrorState extends StatelessWidget {
  const DErrorState({super.key, required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => DEmptyState(
        icon: Icons.error_outline_rounded,
        title: tr('Something went wrong'),
        message: message.replaceFirst('Exception: ', ''),
        action: onRetry == null ? null : tr('Try again'),
        onAction: onRetry,
      );
}

enum DTone { neutral, positive, negative }

void showDSnack(BuildContext context, String message, {DTone tone = DTone.neutral}) {
  final color = switch (tone) {
    DTone.positive => DColors.positive,
    DTone.negative => DColors.negative,
    DTone.neutral => DColors.textSecondary,
  };
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Row(
        children: [
          Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: DSpace.x3),
          Expanded(child: Text(message.replaceFirst('Exception: ', ''))),
        ],
      ),
    ));
}

/// Confirmation dialog in the house style. Returns true on confirm.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirm,
  bool danger = false,
}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actionsPadding: const EdgeInsets.fromLTRB(DSpace.x4, 0, DSpace.x4, DSpace.x4),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Back'))),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: TextButton.styleFrom(foregroundColor: danger ? DColors.negative : DColors.accent),
          child: Text(confirm),
        ),
      ],
    ),
  );
  return r == true;
}

/// Money in one format everywhere: "46,500 JOD".
String formatJod(num? v, {bool withUnit = true}) {
  if (v == null) return '—';
  final n = v.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  return withUnit ? tr('{n} JOD', {'n': n}) : n;
}
