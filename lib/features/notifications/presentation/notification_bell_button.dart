import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/widgets/badged_icon_button.dart';
import '../../../generated/l10n/app_localizations.dart';
import '../../auth/domain/auth_controller.dart';
import '../domain/notifications_controller.dart';

class NotificationBellButton extends ConsumerWidget {
  const NotificationBellButton({required this.onPressed, super.key});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authenticated = ref.watch(
      authControllerProvider.select((auth) => auth.isAuthenticated),
    );
    final count = authenticated
        ? ref.watch(notificationUnreadCountProvider).value ?? 0
        : 0;
    return BadgedIconButton(
      label: AppLocalizations.of(context).notificationsTitle,
      icon: Icons.notifications_none,
      onPressed: onPressed,
      count: count,
    );
  }
}
