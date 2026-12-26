import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pocketcrm/core/utils/color_utils.dart';
import 'package:pocketcrm/l10n/app_localizations.dart';

/// Twenty-style dark/light adaptive error banner for forms and bottom sheets.
class TwentyErrorBanner extends StatelessWidget {
  final String message;

  const TwentyErrorBanner({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: scheme.error.withValues(alpha: 0.35),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: scheme.error, size: 19),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: scheme.error,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Twenty-style avatar:
/// - People use circular avatars (`isSquare: false`)
/// - Companies and custom objects use rounded-square avatars (`isSquare: true`)
/// Gracefully falls back to monogram initials when network image fails (e.g. 404).
class TwentyAvatar extends StatelessWidget {
  final String label;
  final String? imageUrl;
  final double size;
  final bool isSquare;
  final IconData? fallbackIcon;

  const TwentyAvatar({
    super.key,
    required this.label,
    this.imageUrl,
    this.size = 44,
    this.isSquare = false,
    this.fallbackIcon,
  });

  String _initials(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '?';
    final parts = trimmed.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (!isSquare && parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return trimmed[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final color = ColorUtils.avatarColor(label);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = isSquare ? (size * 0.24).clamp(8.0, 16.0) : size / 2;

    Widget fallback() => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: color.withValues(alpha: isDark ? 0.20 : 0.12),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: color.withValues(alpha: isDark ? 0.30 : 0.20),
              width: 1,
            ),
          ),
          alignment: Alignment.center,
          child: fallbackIcon != null && label.trim().isEmpty
              ? Icon(fallbackIcon, color: color, size: size * 0.46)
              : Text(
                  _initials(label),
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w700,
                    fontSize: (size * 0.36).clamp(11.0, 32.0),
                    letterSpacing: -0.3,
                  ),
                ),
        );

    final hasValidImage = imageUrl != null && imageUrl!.trim().isNotEmpty;
    if (!hasValidImage) return fallback();

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: CachedNetworkImage(
        imageUrl: imageUrl!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        placeholder: (_, _) => fallback(),
        errorWidget: (_, _, _) => fallback(),
      ),
    );
  }
}

/// Twenty-style soft colored pill badge (used for SELECT tags, stages, counts).
class TwentyPillBadge extends StatelessWidget {
  final String label;
  final Color? color;
  final IconData? icon;
  final VoidCallback? onTap;

  const TwentyPillBadge({
    super.key,
    required this.label,
    this.color,
    this.icon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveColor = color ?? ColorUtils.stageColor(label);
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: effectiveColor.withValues(alpha: isDark ? 0.18 : 0.11),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: effectiveColor.withValues(alpha: isDark ? 0.32 : 0.22),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: effectiveColor),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: effectiveColor,
                letterSpacing: -0.1,
              ),
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return pill;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: pill,
    );
  }
}

/// Item definition for [TwentyQuickActionBar].
class TwentyQuickActionItem {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? accentColor;

  const TwentyQuickActionItem({
    required this.icon,
    required this.label,
    this.onTap,
    this.accentColor,
  });
}

/// Horizontal row of thumb-friendly quick actions for record detail headers.
class TwentyQuickActionBar extends StatelessWidget {
  final List<TwentyQuickActionItem> actions;

  const TwentyQuickActionBar({super.key, required this.actions});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Row(
      children: actions.map((item) {
        final enabled = item.onTap != null;
        final iconColor = enabled
            ? (item.accentColor ?? scheme.primary)
            : scheme.onSurfaceVariant.withValues(alpha: 0.38);

        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Material(
              color: theme.cardColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
                side: BorderSide(color: theme.dividerColor, width: 1),
              ),
              child: InkWell(
                onTap: item.onTap,
                borderRadius: BorderRadius.circular(11),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(item.icon, size: 20, color: iconColor),
                      const SizedBox(height: 5),
                      Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: enabled
                              ? scheme.onSurface
                              : scheme.onSurfaceVariant.withValues(alpha: 0.38),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

/// Crisp Twenty-style search bar with clear button.
class TwentySearchField extends StatefulWidget {
  final TextEditingController? controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final Key? fieldKey;

  const TwentySearchField({
    super.key,
    this.controller,
    required this.hintText,
    required this.onChanged,
    this.fieldKey,
  });

  @override
  State<TwentySearchField> createState() => _TwentySearchFieldState();
}

class _TwentySearchFieldState extends State<TwentySearchField> {
  late final TextEditingController _internalController;
  bool _ownsController = false;

  TextEditingController get _ctrl => widget.controller ?? _internalController;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      _internalController = TextEditingController();
      _ownsController = true;
    }
    _ctrl.addListener(_onTextChange);
  }

  void _onTextChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ctrl.removeListener(_onTextChange);
    if (_ownsController) {
      _internalController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 40,
      child: TextField(
        key: widget.fieldKey,
        controller: _ctrl,
        onChanged: widget.onChanged,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurface,
        ),
        decoration: InputDecoration(
          hintText: widget.hintText,
          prefixIcon: Icon(
            Icons.search_rounded,
            size: 19,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          suffixIcon: _ctrl.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.close_rounded, size: 17),
                  padding: EdgeInsets.zero,
                  onPressed: () {
                    _ctrl.clear();
                    widget.onChanged('');
                  },
                )
              : null,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
          filled: true,
          fillColor: theme.colorScheme.surfaceContainerHighest,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: theme.dividerColor, width: 1),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: theme.dividerColor, width: 1),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: theme.colorScheme.primary, width: 1.5),
          ),
        ),
      ),
    );
  }
}

/// Formats a timestamp into a friendly relative string (e.g. "2h ago", "Yesterday", "24 Dec").
String formatRelativeDate(DateTime dateTime, AppLocalizations l10n, {String? locale}) {
  final local = dateTime.toLocal();
  final now = DateTime.now();
  final diff = now.difference(local);

  if (diff.inSeconds < 60 && !diff.isNegative) {
    return l10n.justNow;
  }
  if (diff.inMinutes < 60 && !diff.isNegative) {
    return l10n.minutesAgo(diff.inMinutes);
  }
  if (diff.inHours < 24 && local.day == now.day && local.month == now.month && local.year == now.year) {
    return l10n.hoursAgo(diff.inHours);
  }

  final todayStart = DateTime(now.year, now.month, now.day);
  final dateStart = DateTime(local.year, local.month, local.day);
  final dayDiff = todayStart.difference(dateStart).inDays;

  final timePart = '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  if (dayDiff == 1) {
    return '${l10n.yesterday} · $timePart';
  }
  if (dayDiff > 1 && dayDiff < 7) {
    return l10n.daysAgo(dayDiff);
  }

  final fmt = local.year == now.year
      ? DateFormat('d MMM · HH:mm', locale)
      : DateFormat('d MMM y', locale);
  return fmt.format(local);
}
