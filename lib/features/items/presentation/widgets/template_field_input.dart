import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/theme/arken_theme.dart';
import 'package:arken/core/utils/date_format.dart';
import 'package:arken/features/auth/domain/password_strength.dart';
import 'package:arken/features/auth/presentation/widgets/strength_meter.dart';
import 'package:arken/features/items/domain/item_template.dart';
import 'package:arken/features/items/domain/vault_overview.dart';
import 'package:arken/core/theme/arken_status_colors.dart';

/// Labeled input generated from a [TemplateField]: keyboard, obscuring,
/// date picker, password generator and strength meter follow the field's
/// type.
class TemplateFieldInput extends StatefulWidget {
  const TemplateFieldInput({
    super.key,
    required this.field,
    required this.controller,
    this.errorText,
    this.onGenerate,
  });

  final TemplateField field;
  final TextEditingController controller;
  final String? errorText;

  /// Fills in a generated password. Only used for generatable fields.
  final String Function()? onGenerate;

  /// Validation message for [value], or null if fine.
  static String? validate(TemplateField field, String value) {
    final v = value.trim();
    if (field.required && v.isEmpty) return '${field.label} is required';
    if (v.isEmpty) return null;
    return switch (field.type) {
      FieldType.monthYear when parseFieldDate(field.type, v) == null =>
        'Use MM/YY',
      FieldType.date when parseFieldDate(field.type, v) == null =>
        'Use YYYY-MM-DD',
      _ => null,
    };
  }

  @override
  State<TemplateFieldInput> createState() => _TemplateFieldInputState();
}

class _TemplateFieldInputState extends State<TemplateFieldInput> {
  late var _obscured = widget.field.type.isObscured;

  TextInputType get _keyboard => switch (widget.field.type) {
    FieldType.multiline => TextInputType.multiline,
    FieldType.password || FieldType.totp => TextInputType.visiblePassword,
    FieldType.pin ||
    FieldType.number ||
    FieldType.cardNumber => TextInputType.number,
    FieldType.email => TextInputType.emailAddress,
    FieldType.url => TextInputType.url,
    FieldType.phone => TextInputType.phone,
    FieldType.monthYear => TextInputType.datetime,
    _ => TextInputType.text,
  };

  Future<void> _pickDate() async {
    final current = parseFieldDate(FieldType.date, widget.controller.text);
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      widget.controller.text = toIsoDate(picked);
      setState(() {});
    }
  }

  void _generate() {
    widget.controller.text = widget.onGenerate!();
    // Show what was generated so the user can see it.
    setState(() => _obscured = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final f = widget.field;
    final isSecret = f.type.isObscured;
    final generatable = f.type.isGeneratable && widget.onGenerate != null;

    final input = TextField(
      controller: widget.controller,
      keyboardType: _keyboard,
      obscureText: _obscured,
      obscuringCharacter: '•',
      readOnly: f.type == FieldType.date,
      onTap: f.type == FieldType.date ? _pickDate : null,
      minLines: f.type == FieldType.multiline ? 3 : 1,
      maxLines: f.type == FieldType.multiline ? 8 : 1,
      autocorrect: !f.sensitive && f.type == FieldType.multiline,
      enableSuggestions: !f.sensitive && !isSecret,
      enableIMEPersonalizedLearning: !f.sensitive,
      inputFormatters: [
        if (f.type == FieldType.pin) FilteringTextInputFormatter.digitsOnly,
        if (f.type == FieldType.cardNumber)
          FilteringTextInputFormatter.allow(RegExp(r'[0-9 ]')),
        if (f.type == FieldType.monthYear) ...[
          FilteringTextInputFormatter.allow(RegExp(r'[0-9/]')),
          LengthLimitingTextInputFormatter(5),
        ],
      ],
      style: isSecret
          ? theme.textTheme.titleMedium?.merge(ArkenTheme.mono)
          : theme.textTheme.titleMedium,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        errorText: widget.errorText,
        hintText: switch (f.type) {
          FieldType.monthYear => 'MM/YY',
          FieldType.date => 'Select a date',
          _ => null,
        },
        suffixIcon: f.type == FieldType.date
            ? const Icon(Icons.calendar_today_outlined)
            : isSecret
            ? IconButton(
                tooltip: _obscured ? 'Show ${f.label}' : 'Hide ${f.label}',
                icon: Icon(
                  _obscured
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
                onPressed: () => setState(() => _obscured = !_obscured),
              )
            : null,
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FormFieldLabel(f.required ? '${f.label} *' : f.label),
          if (generatable)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: input),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: _generate,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, ArkenTheme.controlHeight),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    foregroundColor: context.colors.secondary,
                  ),
                  icon: const Icon(Icons.autorenew_rounded),
                  label: const Text('Generate'),
                ),
              ],
            )
          else
            input,
          if (f.type == FieldType.password &&
              widget.controller.text.isNotEmpty) ...[
            const SizedBox(height: 10),
            _InlineStrength(password: widget.controller.text),
          ],
        ],
      ),
    );
  }
}

/// Muted label above a form input.
class FormFieldLabel extends StatelessWidget {
  const FormFieldLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
        color: context.colors.onSurfaceVariant,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

/// Four segments plus "Very strong · 16 chars".
class _InlineStrength extends StatelessWidget {
  const _InlineStrength({required this.password});
  final String password;

  @override
  Widget build(BuildContext context) {
    final strength = estimatePasswordStrength(password);
    final color = StrengthMeter.colorFor(context, strength);
    return Row(
      children: [
        for (var i = 0; i < 4; i++) ...[
          Expanded(
            child: Container(
              height: 5,
              decoration: BoxDecoration(
                color: i < strength.segments
                    ? color
                    : context.colors.outlineVariant,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          const SizedBox(width: 6),
        ],
        const SizedBox(width: 4),
        Text(
          '${strength.label} · ${password.length} chars',
          style: Theme.of(context).textTheme.labelLarge
              ?.copyWith(color: color, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
