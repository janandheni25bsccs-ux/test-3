import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/user_account.dart';
import '../state/auth_controller.dart';
import '../theme/app_theme.dart';

/// Monogram shown in avatars while a user is available (including during the
/// brief sign-out transition, when [user] is already null).
String accountInitials(UserAccount? user) => user?.initials ?? 'CC';

/// Asks for confirmation, then signs the current user out.
///
/// Set [closeRoute] when invoked from a sheet or dialog (such as Settings) so
/// that overlay is dismissed before the app swaps back to the auth screen.
Future<void> confirmSignOut(
  BuildContext context, {
  bool closeRoute = false,
}) async {
  final auth = context.read<AuthController>();
  final colors = context.colors;
  final email = auth.currentUser?.email;

  final confirmed = await showDialog<bool>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.46),
    builder: (dialogContext) => AlertDialog(
      backgroundColor: colors.surface,
      titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
      contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      title: Text(
        'Sign out of CalendarCraft?',
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.2,
          color: colors.textPrimary,
        ),
      ),
      content: Text(
        email == null
            ? 'You will need to sign in again to open your calendar. Your events stay saved on this device.'
            : 'You will need to sign in again as $email to open your calendar. Your events stay saved on this device.',
        style: TextStyle(
          fontSize: 13.5,
          height: 1.5,
          fontWeight: FontWeight.w500,
          color: colors.textSecondary,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          style: TextButton.styleFrom(foregroundColor: colors.textSecondary),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: FilledButton.styleFrom(
            foregroundColor: Colors.white,
            minimumSize: const Size(0, 40),
          ),
          child: const Text('Sign out'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;

  final messenger = ScaffoldMessenger.of(context);
  if (closeRoute) {
    Navigator.of(context).pop();
  }
  await auth.logOut();
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    const SnackBar(
      content: Text('You have been signed out'),
      duration: Duration(seconds: 2),
    ),
  );
}
