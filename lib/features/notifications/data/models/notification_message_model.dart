import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';

import '../../domain/entities/notification_message.dart';
import '../../domain/enums/notification_type.dart';

class NotificationMessageModel extends NotificationMessage {
  const NotificationMessageModel({
    required super.type,
    super.id,
    super.title,
    super.body,
  });

  factory NotificationMessageModel.fromRemoteMessage(RemoteMessage message) {
    final data = message.data;
    final notification = message.notification;

    return NotificationMessageModel(
      id: _stringValue(data['notificationId']) ?? message.messageId,
      type: NotificationType.fromValue(data['type']),
      title: notification?.title ?? _stringValue(data['title']),
      body: notification?.body ?? _stringValue(data['body']),
    );
  }

  static NotificationMessageModel? fromLocalPayload(String? payload) {
    if (payload == null || payload.isEmpty) return null;

    try {
      final decoded = jsonDecode(payload);
      if (decoded is! Map<String, dynamic>) return null;

      return NotificationMessageModel(
        id: _stringValue(decoded['notificationId']),
        type: NotificationType.fromValue(decoded['type']),
      );
    } on FormatException {
      return null;
    }
  }

  String toLocalPayload() =>
      jsonEncode({'notificationId': id, 'type': type.value});

  static String? _stringValue(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
