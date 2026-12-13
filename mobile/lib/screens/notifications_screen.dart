import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/user_profile.dart';
import '../services/api_client.dart';
import '../services/auth_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/centered_content.dart';
import '../widgets/language_button.dart';
import '../widgets/status_message.dart';
import 'booking_details_screen.dart';

/// The top-bar bell with the server's unread count. It refreshes when the notification list is closed.
class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key, required this.auth, required this.onToggleLanguage});

  final AuthController auth;
  final VoidCallback onToggleLanguage;

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  int _unread = 0;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      final inbox = await widget.auth.authorized((api, idToken) => api.fetchNotifications(idToken));
      if (mounted) {
        setState(() => _unread = inbox.unreadCount);
      }
    } on Exception {
      // Without a count the bell still opens the list, which shows the error itself.
    }
  }

  Future<void> _open() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => NotificationsScreen(auth: widget.auth, onToggleLanguage: widget.onToggleLanguage),
      ),
    );
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: AppLocalizations.of(context).notificationsTitle,
      color: Colors.white,
      visualDensity: VisualDensity.compact,
      icon: Badge(
        isLabelVisible: _unread > 0,
        label: Text('$_unread'),
        child: const Icon(Icons.notifications_outlined),
      ),
      onPressed: _open,
    );
  }
}

/// The signed-in user's notifications, newest first. Opening one marks it read; a customer's booking notification
/// also opens that booking.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, required this.auth, required this.onToggleLanguage});

  final AuthController auth;
  final VoidCallback onToggleLanguage;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  NotificationInbox? _inbox;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final inbox = await widget.auth.authorized((api, idToken) => api.fetchNotifications(idToken));
      if (mounted) {
        setState(() => _inbox = inbox);
      }
    } on Exception {
      if (mounted) {
        setState(() => _failed = true);
      }
    }
  }

  /// Sends a read change and shows the list the server returns. If it fails, the list stays as it was and the user
  /// is told, so they can try again; returns whether it succeeded.
  Future<bool> _update(Future<NotificationInbox> Function(ApiClient api, String idToken) request) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = AppLocalizations.of(context).notificationActionFailed;
    try {
      final inbox = await widget.auth.authorized(request);
      if (mounted) {
        setState(() => _inbox = inbox);
      }
      return true;
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
      return false;
    }
  }

  Future<void> _markAllRead() => _update((api, idToken) => api.markAllNotificationsRead(idToken));

  Future<void> _open(AppNotification notification) async {
    if (!notification.read && !await _update((api, idToken) => api.markNotificationRead(idToken, notification.id))) {
      return;
    }
    final bookingId = notification.bookingId;
    if (bookingId != null && widget.auth.profile?.role == UserRole.customer && mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) => BookingDetailsScreen(
            auth: widget.auth,
            onToggleLanguage: widget.onToggleLanguage,
            bookingId: bookingId,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final inbox = _inbox;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.notificationsTitle),
        actions: [
          if (inbox != null && inbox.unreadCount > 0)
            TextButton(
              onPressed: _markAllRead,
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              child: Text(l10n.markAllRead),
            ),
          LanguageButton(onPressed: widget.onToggleLanguage),
        ],
      ),
      body: CenteredContent(
        child: switch (inbox) {
          _ when _failed => StatusMessage(
              icon: Icons.cloud_off_outlined,
              title: l10n.notificationsLoadFailed,
              actionLabel: l10n.retry,
              onAction: _load,
            ),
          null => StatusMessage.loading(message: l10n.notificationsTitle),
          NotificationInbox(notifications: []) => StatusMessage(
              icon: Icons.notifications_none_outlined,
              title: l10n.notificationsEmpty,
            ),
          _ => ListView(
              children: [
                for (final notification in inbox.notifications)
                  _NotificationTile(notification: notification, onTap: () => _open(notification)),
              ],
            ),
        },
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  /// A localized text from the notification type and booking number. Other notifications are only in the server's
  /// message.
  String _title(AppLocalizations l10n) => switch ((notification.type, notification.bookingId)) {
        ('new_booking', final int id) => l10n.notificationNewBooking(id),
        ('booking_confirmation', final int id) => l10n.notificationBookingConfirmed(id),
        ('booking_cancelled', final int id) => l10n.notificationBookingCancelled(id),
        ('rating_request', final int id) => l10n.notificationRatingRequest(id),
        _ => notification.message,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sentOn = DateFormat.yMMMd(l10n.localeName).add_jm().format(notification.sentAt.toLocal());
    final reason = notification.reason;
    final ownerCancelled = reason == null
        ? null
        : '${l10n.notificationOwnerReason(reason)}\n'
            '${notification.refunded == true ? l10n.paymentRefundedHint : l10n.paymentCancelledHint}';
    return ListTile(
      onTap: onTap,
      leading: Icon(
        notification.read ? Icons.notifications_none_outlined : Icons.notifications_active,
        color: notification.read ? AppColors.muted : AppColors.teal,
        semanticLabel: notification.read ? null : l10n.unreadLabel,
      ),
      title: Text(
        _title(l10n),
        style: TextStyle(fontWeight: notification.read ? FontWeight.w400 : FontWeight.w700),
      ),
      subtitle: Text(ownerCancelled == null ? sentOn : '$ownerCancelled\n$sentOn'),
    );
  }
}
