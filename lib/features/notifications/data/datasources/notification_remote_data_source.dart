import 'package:fiuuassistant/features/notifications/data/models/notification_preferences_model.dart';

import '../models/notification_device_model.dart';

abstract class NotificationRemoteDataSource {
  Future<void> saveDevice({
    required String userId,
    required NotificationDeviceModel device,
  });

  Future<void> disableDevice({
    required String userId,
    required String deviceId,
  });

  Future<NotificationPreferencesModel?> getPreferences({
    required String userId,
  });

  Future<void> savePreferences({
    required String userId,
    required NotificationPreferencesModel preferences,
  });
}
