import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:arken/core/theme/arken_status_colors.dart';

/// Labeled, obscured password input with optional lock icon and
/// show/hide toggle. Disables autocorrect, suggestions and autofill
/// learning so the password doesn't leak into keyboard dictionaries.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.label,
    required this.controller,
    this.showLockIcon = false,
    this.showVisibilityToggle = false,
    this.errorText,
    this.autofocus = false,
    this.enabled = true,
    this.textInputAction = TextInputAction.done,
    this.onChanged,
    this.onSubmitted,
    this.showLabel = true,
  });

  /// When false, [label] becomes the hint inside the field instead.
  final bool showLabel;

  final String label;
  final TextEditingController controller;
  final bool showLockIcon;
  final bool showVisibilityToggle;
  final String? errorText;
  final bool autofocus;
  final bool enabled;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  var _obscured = true;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.showLabel) ...[
          Text(
            widget.label,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
        ],
        TextField(
          controller: widget.controller,
          autofocus: widget.autofocus,
          enabled: widget.enabled,
          obscureText: _obscured,
          obscuringCharacter: '•',
          autocorrect: false,
          enableSuggestions: false,
          enableIMEPersonalizedLearning: false,
          keyboardType: TextInputType.visiblePassword,
          textInputAction: widget.textInputAction,
          inputFormatters: [LengthLimitingTextInputFormatter(256)],
          style: theme.textTheme.titleMedium?.copyWith(letterSpacing: 1.5),
          onChanged: widget.onChanged,
          onSubmitted: widget.onSubmitted,
          decoration: InputDecoration(
            hintText: widget.showLabel ? null : widget.label,
            hintStyle: theme.textTheme.titleMedium?.copyWith(
              color: context.colors.onSurfaceVariant,
            ),
            errorText: widget.errorText,
            prefixIcon: widget.showLockIcon
                ? const Icon(Icons.lock_outline_rounded)
                : null,
            suffixIcon: widget.showVisibilityToggle
                ? Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: IconButton(
                      style: IconButton.styleFrom(
                        backgroundColor: context.colors.secondary.withValues(
                          alpha: 0.12,
                        ),
                        foregroundColor: context.colors.secondary,
                      ),
                      tooltip: _obscured ? 'Show password' : 'Hide password',
                      icon: Icon(
                        _obscured
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                      onPressed: () => setState(() => _obscured = !_obscured),
                    ),
                  )
                : null,
          ),
        ),
      ],
    );
  }
}
