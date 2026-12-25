import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_text_styles.dart';

enum ButtonVariant { primary, secondary, danger, ghost }

class ActionButton extends StatefulWidget {
  final String? text;
  final IconData? icon;
  final VoidCallback? onPressed;
  final ButtonVariant variant;
  final bool isLoading;
  final double? height;
  final EdgeInsetsGeometry? padding;
  final String? tooltip;

  const ActionButton({
    super.key,
    this.text,
    this.icon,
    required this.onPressed,
    this.variant = ButtonVariant.primary,
    this.isLoading = false,
    this.height = 42,
    this.padding,
    this.tooltip,
  });

  @override
  State<ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<ActionButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Color bg;
    Color border;
    Color textColor;

    switch (widget.variant) {
      case ButtonVariant.primary:
        bg = _isHovered ? AppColors.primaryHover : AppColors.primary;
        border = Colors.transparent;
        textColor = Colors.white;
        break;
      case ButtonVariant.secondary:
        bg = _isHovered
            ? (isDark ? const Color(0xFF1E283D) : const Color(0xFFE2E8F0))
            : (isDark ? AppColors.darkCard : AppColors.lightCard);
        border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
        textColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
        break;
      case ButtonVariant.danger:
        bg = _isHovered
            ? AppColors.error
            : AppColors.error.withValues(alpha: 0.15);
        border = AppColors.error.withValues(alpha: 0.3);
        textColor = _isHovered ? Colors.white : AppColors.error;
        break;
      case ButtonVariant.ghost:
        bg = _isHovered
            ? (isDark ? const Color(0xFF1E283D) : const Color(0xFFE2E8F0))
            : Colors.transparent;
        border = Colors.transparent;
        textColor = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
        break;
    }

    Widget content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.isLoading)
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(textColor),
            ),
          )
        else ...[
          if (widget.icon != null) ...[
            Icon(widget.icon, size: 18, color: textColor),
            if (widget.text != null) const SizedBox(width: 8),
          ],
          if (widget.text != null)
            Flexible(
              child: Text(
                widget.text!,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: AppTextStyles.button(
                  color: textColor,
                  weight: widget.variant == ButtonVariant.primary
                      ? FontWeight.w700
                      : FontWeight.w600,
                ),
              ),
            ),
        ],
      ],
    );

    Widget button = MouseRegion(
      cursor: widget.onPressed != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.isLoading ? null : widget.onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: widget.height,
          padding: widget.padding ??
              const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: AppDimensions.roundedMedium,
            border: Border.all(color: border, width: 1),
            boxShadow: [
              if (widget.variant == ButtonVariant.primary && _isHovered)
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
            ],
          ),
          child: content,
        ),
      ),
    );

    if (widget.tooltip != null) {
      return Tooltip(message: widget.tooltip!, child: button);
    }
    return button;
  }
}
