import 'package:flutter/material.dart';
import 'package:pocketcrm/core/theme/app_colors.dart';
import 'package:pocketcrm/core/utils/demo_utils.dart';

class SnackbarHelper {
  static void showSuccess(BuildContext context, String message) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              Icons.check_circle_rounded,
              color: isDark ? AppColors.darkSuccess : Colors.white,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                  fontSize: 13.5,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: isDark ? const Color(0xFF1F2922) : const Color(0xFF18181B),
        behavior: SnackBarBehavior.floating,
        elevation: 2,
        duration: const Duration(seconds: 3),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: isDark
                ? AppColors.darkSuccess.withValues(alpha: 0.35)
                : Colors.white12,
          ),
        ),
      ),
    );
  }

  static void showError(BuildContext context, String message) {
    if (message.contains('Demo mode: Modification is not allowed') ||
        message.contains('Exception: Demo mode')) {
      DemoUtils.showDemoBlockSheet(context);
      return;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              Icons.error_outline_rounded,
              color: isDark ? AppColors.darkError : Colors.white,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                  fontSize: 13.5,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: isDark ? AppColors.darkErrorBg : AppColors.lightError,
        behavior: SnackBarBehavior.floating,
        elevation: 2,
        duration: const Duration(seconds: 4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: isDark ? AppColors.darkErrorBorder : Colors.transparent,
          ),
        ),
      ),
    );
  }

  static void showInfo(BuildContext context, String message) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              Icons.info_outline_rounded,
              color: isDark ? scheme.primary : Colors.white,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                  fontSize: 13.5,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: isDark ? AppColors.darkSurfaceHigh : const Color(0xFF18181B),
        behavior: SnackBarBehavior.floating,
        elevation: 2,
        duration: const Duration(seconds: 2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: isDark ? AppColors.darkBorder : Colors.white12,
          ),
        ),
      ),
    );
  }
}
