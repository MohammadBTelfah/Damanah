import 'package:material_ui/material_ui.dart';
import 'ui.dart';
import '../i18n/i18n.dart';

/// Shared layout for login, sign-up and password screens:
/// back button, title + subtitle, then the form, capped at 480 wide.
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.title,
    this.subtitle,
    this.eyebrow,
    required this.children,
    this.footer,
    this.onBack,
  });

  final String title;
  final String? subtitle;
  final String? eyebrow;
  final List<Widget> children;
  final Widget? footer;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: onBack ?? () => Navigator.maybePop(context),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(DSpace.page, DSpace.x2, DSpace.page, DSpace.x8),
              children: [
                FadeRise(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (eyebrow != null) ...[
                        Text(eyebrow!, style: DText.label.copyWith(color: DColors.accent)),
                        const SizedBox(height: DSpace.x2),
                      ],
                      Text(title, style: DText.title.copyWith(fontSize: 26)),
                      if (subtitle != null) ...[
                        const SizedBox(height: DSpace.x2),
                        Text(subtitle!, style: DText.secondary),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: DSpace.x8),
                FadeRise(index: 1, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
                if (footer != null) ...[
                  const SizedBox(height: DSpace.x6),
                  FadeRise(index: 2, child: footer!),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Text field with its label above, the way forms read best on phones.
class DField extends StatelessWidget {
  const DField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.keyboardType,
    this.obscure = false,
    this.validator,
    this.suffix,
    this.prefixIcon,
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
    this.autofillHints,
    this.maxLines = 1,
    this.enabled = true,
    this.helper,
    this.onChanged,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final TextInputType? keyboardType;
  final bool obscure;
  final String? Function(String?)? validator;
  final Widget? suffix;
  final IconData? prefixIcon;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;
  final Iterable<String>? autofillHints;
  final int maxLines;
  final bool enabled;
  final String? helper;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: DSpace.x4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: DText.label),
          const SizedBox(height: DSpace.x2),
          TextFormField(
            controller: controller,
            keyboardType: keyboardType,
            obscureText: obscure,
            validator: validator,
            enabled: enabled,
            maxLines: obscure ? 1 : maxLines,
            textInputAction: textInputAction,
            onFieldSubmitted: onSubmitted,
            onChanged: onChanged,
            autofillHints: autofillHints,
            style: DText.body,
            cursorColor: DColors.accent,
            decoration: InputDecoration(
              hintText: hint,
              helperText: helper,
              helperStyle: DText.caption,
              suffixIcon: suffix,
              prefixIcon: prefixIcon == null ? null : Icon(prefixIcon, size: 18),
            ),
          ),
        ],
      ),
    );
  }
}

/// Password field with a show/hide toggle.
class DPasswordField extends StatefulWidget {
  const DPasswordField({
    super.key,
    required this.label,
    required this.controller,
    this.validator,
    this.textInputAction = TextInputAction.done,
    this.onSubmitted,
    this.helper,
    this.autofillHints = const [AutofillHints.password],
  });
  final String label;
  final TextEditingController controller;
  final String? Function(String?)? validator;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;
  final String? helper;
  final Iterable<String>? autofillHints;

  @override
  State<DPasswordField> createState() => _DPasswordFieldState();
}

class _DPasswordFieldState extends State<DPasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    return DField(
      label: widget.label,
      controller: widget.controller,
      obscure: _hidden,
      validator: widget.validator,
      textInputAction: widget.textInputAction,
      onSubmitted: widget.onSubmitted,
      helper: widget.helper,
      autofillHints: widget.autofillHints,
      suffix: IconButton(
        tooltip: _hidden ? tr('Show password') : tr('Hide password'),
        icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 18),
        onPressed: () => setState(() => _hidden = !_hidden),
      ),
    );
  }
}

/// Matches the server rule: 8+ chars, upper, lower, number, special.
String? strongPasswordValidator(String? v) {
  final s = v ?? '';
  if (s.length < 8) return tr('At least 8 characters');
  if (!RegExp(r'[A-Z]').hasMatch(s)) return tr('Add an uppercase letter');
  if (!RegExp(r'[a-z]').hasMatch(s)) return tr('Add a lowercase letter');
  if (!RegExp(r'\d').hasMatch(s)) return tr('Add a number');
  if (!RegExp(r'[@$!%*?#&]').hasMatch(s)) return r'Add a symbol: @ $ ! % * ? # &';
  return null;
}

String? emailValidator(String? v) {
  final s = (v ?? '').trim();
  if (s.isEmpty) return tr('Enter your e-mail');
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s)) return 'Enter a valid e-mail';
  return null;
}

/// A tappable row for picking a file or scanning a document.
/// Shows a check and the file name once done.
class DFileTile extends StatelessWidget {
  const DFileTile({
    super.key,
    required this.icon,
    required this.title,
    required this.hint,
    this.doneLabel,
    this.onTap,
    this.optional = false,
  });

  final IconData icon;
  final String title;
  final String hint;
  final String? doneLabel;
  final VoidCallback? onTap;
  final bool optional;

  @override
  Widget build(BuildContext context) {
    final done = doneLabel != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: DSpace.x3),
      child: DCard(
        onTap: onTap,
        padding: const EdgeInsets.all(DSpace.x4),
        borderColor: done ? DColors.accent.withValues(alpha: 0.35) : DColors.hairline,
        child: Row(
          children: [
            DIconBox(done ? Icons.check_rounded : icon, color: done ? DColors.accent : DColors.textSecondary),
            const SizedBox(width: DSpace.x3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(child: Text(title, style: DText.bodyStrong.copyWith(fontSize: 14))),
                      if (optional) ...[
                        const SizedBox(width: DSpace.x2),
                        Text(tr('Optional'), style: DText.caption.copyWith(fontSize: 12)),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(done ? doneLabel! : hint, style: DText.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, size: 20, color: DColors.textMuted),
          ],
        ),
      ),
    );
  }
}

/// Small section label inside long forms.
class DFormSection extends StatelessWidget {
  const DFormSection(this.title, {super.key, this.first = false});
  final String title;
  final bool first;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: first ? 0 : DSpace.x4, bottom: DSpace.x4),
      child: Row(
        children: [
          Text(title, style: DText.label.copyWith(color: DColors.text)),
          const SizedBox(width: DSpace.x3),
          const Expanded(child: DimensionLine()),
        ],
      ),
    );
  }
}
