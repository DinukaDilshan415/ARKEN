import 'package:material_ui/material_ui.dart';

import 'package:arken/core/theme/arken_theme.dart';
import 'package:arken/core/utils/date_format.dart';
import 'package:arken/core/widgets/square_icon_button.dart';
import 'package:arken/features/auth/domain/password_strength.dart';
import 'package:arken/features/auth/presentation/widgets/strength_meter.dart';
import 'package:arken/features/items/domain/item_template.dart';
import 'package:arken/features/items/domain/vault_overview.dart';
import 'package:arken/core/theme/arken_status_colors.dart';

/// One label/value row on the item detail screen, with reveal (for
/// sensitive fields) and copy actions.
class DetailFieldRow extends StatefulWidget {
  const DetailFieldRow({
    super.key,
    required this.field,
    required this.value,
    required this.onCopy,
    this.changed = false,
  });

  /// Highlights a value that differs from the current version (history).
  final bool changed;
  final TemplateField field;
  final String value;
  final VoidCallback onCopy;

  @override
  State<DetailFieldRow> createState() => _DetailFieldRowState();
}

class _DetailFieldRowState extends State<DetailFieldRow> {
  var _revealed = false;

  String get _display {
    final f = widget.field;
    if (f.sensitive && !_revealed) {
      return '•' * widget.value.length.clamp(8, 16);
    }
    if (f.type == FieldType.date) {
      final d = parseFieldDate(f.type, widget.value);
      if (d != null) return formatDate(d);
    }
    return widget.value;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final f = widget.field;
    final masked = f.sensitive && !_revealed;
    final strength = f.type == FieldType.password
        ? estimatePasswordStrength(widget.value)
        : null;

    final valueStyle = theme.textTheme.titleMedium?.copyWith(
      color: f.type == FieldType.url ? context.colors.secondary : null,
      letterSpacing: masked ? 3 : null,
    );

    return Container(
      color: widget.changed ? context.colors.tertiaryContainer : null,
      padding: const EdgeInsets.fromLTRB(20, 14, 14, 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    text: f.label,
                    children: [
                      if (strength != null && strength != PasswordStrength.none)
                        TextSpan(
                          text: ' · ${strength.label}',
                          style: TextStyle(
                            color: StrengthMeter.colorFor(context, strength),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      if (widget.changed)
                        TextSpan(
                          text: ' · Changed',
                          style: TextStyle(
                            color: context.colors.onTertiaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: context.colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Semantics(
                  label: masked ? '${f.label}, hidden' : null,
                  excludeSemantics: masked,
                  child: Text(
                    _display,
                    style: f.type.isObscured && !masked
                        ? valueStyle?.merge(ArkenTheme.mono)
                        : valueStyle,
                  ),
                ),
              ],
            ),
          ),
          if (f.sensitive) ...[
            SquareIconButton(
              icon: _revealed
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              tooltip: _revealed ? 'Hide ${f.label}' : 'Show ${f.label}',
              background: context.colors.surface,
              onPressed: () => setState(() => _revealed = !_revealed),
            ),
            const SizedBox(width: 8),
          ],
          SquareIconButton(
            icon: Icons.copy_rounded,
            tooltip: 'Copy ${f.label}',
            background: context.colors.surface,
            onPressed: widget.onCopy,
          ),
        ],
      ),
    );
  }
}
