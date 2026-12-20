import 'package:flutter/material.dart';
import 'package:masjid_app/components/hudhud_play.dart';

/// Kolom isian Stitch: label tebal, ikon depan, bingkai 2px.
class PlayField extends StatelessWidget {
  const PlayField({
    super.key,
    required this.label,
    required this.hint,
    required this.icon,
    required this.controller,
    this.validator,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.onSubmitted,
    this.suffix,
    this.autofillHints,
    this.readOnly = false,
    this.enabled = true,
  });

  final String label;
  final String hint;
  final IconData icon;
  final TextEditingController controller;
  final FormFieldValidator<String>? validator;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final Widget? suffix;
  final Iterable<String>? autofillHints;
  final bool readOnly;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color c) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(HudhudPlay.radiusInput),
          borderSide: BorderSide(color: c, width: 2),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style:
                HudhudPlay.text(14, weight: FontWeight.w700, height: 18 / 14)),
        const SizedBox(height: 4),
        TextFormField(
          controller: controller,
          validator: validator,
          obscureText: obscureText,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          onFieldSubmitted: onSubmitted,
          autofillHints: autofillHints,
          readOnly: readOnly,
          enabled: enabled,
          style: HudhudPlay.text(14),
          cursorColor: HudhudPlay.primary,
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: readOnly || !enabled
                ? const Color(0xFFF8F0ED)
                : HudhudPlay.card,
            hintText: hint,
            hintStyle: HudhudPlay.text(14, color: HudhudPlay.hint),
            prefixIcon: Padding(
              padding: const EdgeInsets.only(left: 14, right: 10),
              child: Icon(icon, color: HudhudPlay.inkMuted, size: 24),
            ),
            prefixIconConstraints:
                const BoxConstraints(minWidth: 48, minHeight: 44),
            suffixIcon: suffix,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            enabledBorder: border(HudhudPlay.outline),
            disabledBorder: border(HudhudPlay.outline),
            focusedBorder: border(HudhudPlay.focus),
            errorBorder: border(HudhudPlay.danger),
            focusedErrorBorder: border(HudhudPlay.danger),
            errorStyle: HudhudPlay.text(13, color: HudhudPlay.danger),
          ),
        ),
      ],
    );
  }
}
