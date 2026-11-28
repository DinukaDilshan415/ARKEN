import 'package:material_ui/material_ui.dart';

import 'package:arken/core/theme/arken_status_colors.dart';

/// Light confirmation toast with a green check, e.g.
/// "Password copied · clears in 30s".
void showSuccessToast(
  BuildContext context,
  String message, {
  SnackBarAction? action,
}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        backgroundColor: context.colors.inverseSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        action: action,
        content: Row(
          children: [
            Icon(Icons.check_rounded, color: context.status.successOnInverse),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: context.colors.onInverseSurface,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
      ),
    );
}

/// Dark error/info toast.
void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
