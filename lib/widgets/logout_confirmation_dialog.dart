import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';

class LogoutConfirmationDialog
    extends StatelessWidget {
  const LogoutConfirmationDialog({
    super.key,
  });

  static Future<bool> show(
    BuildContext context,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          const LogoutConfirmationDialog(),
    );

    return confirmed == true;
  }

  @override
  Widget build(BuildContext context) {
    final isDark =
        Theme.of(context).brightness ==
            Brightness.dark;

    final dangerColor =
        AppColors.statusError(isDark);

    return AlertDialog(
      key: const Key(
        'logout_confirmation_dialog',
      ),
      backgroundColor:
          AppColors.surface(isDark),
      shape: RoundedRectangleBorder(
        borderRadius:
            BorderRadius.circular(20),
      ),
      icon: Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          color: dangerColor.withValues(
            alpha: 0.12,
          ),
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: Icon(
          Icons.logout,
          size: 32,
          color: dangerColor,
        ),
      ),
      title: Text(
        'Log Keluar?',
        textAlign: TextAlign.center,
        style: AppTypography.headingMedium(
          isDark,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Adakah anda pasti mahu '
            'Log Keluar daripada UPP ONE?',
            textAlign: TextAlign.center,
            style: AppTypography.bodyMedium(
              isDark,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Anda perlu Log Masuk semula '
            'untuk mengakses sistem.',
            textAlign: TextAlign.center,
            style: AppTypography.bodySmall(
              isDark,
            ),
          ),
        ],
      ),
      actionsAlignment:
          MainAxisAlignment.center,
      actions: [
        OutlinedButton(
          key: const Key(
            'logout_confirmation_cancel',
          ),
          onPressed: () {
            Navigator.of(context).pop(false);
          },
          child: const Text('Batal'),
        ),
        ElevatedButton(
          key: const Key(
            'logout_confirmation_confirm',
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor:
                const Color(0xFFDC2626),
            foregroundColor: Colors.white,
          ),
          onPressed: () {
            Navigator.of(context).pop(true);
          },
          child: const Text('Log Keluar'),
        ),
      ],
    );
  }
}
