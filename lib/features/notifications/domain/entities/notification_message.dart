import '../enums/notification_type.dart';

class NotificationMessage {
  const NotificationMessage({
    required this.type,
    this.id,
    this.title,
    this.body,
  });

  final String? id;
  final NotificationType type;
  final String? title;
  final String? body;

  bool get hasDisplayContent =>
      (title?.trim().isNotEmpty ?? false) || (body?.trim().isNotEmpty ?? false);
}
