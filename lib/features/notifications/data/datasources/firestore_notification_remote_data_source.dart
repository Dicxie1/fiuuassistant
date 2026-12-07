import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/notification_device_model.dart';
import '../models/notification_preferences_model.dart';
import 'notification_remote_data_source.dart';

class FirestoreNotificationRemoteDataSource
    implements NotificationRemoteDataSource {
  final FirebaseFirestore _firestore;

  FirestoreNotificationRemoteDataSource({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _deviceReference({
    required String userId,
    required String deviceId,
  }) {
    _validateDocumentId(userId, 'userId');
    _validateDocumentId(deviceId, 'deviceId');

    return _firestore
        .collection('users')
        .doc(userId)
        .collection('devices')
        .doc(deviceId);
  }

  DocumentReference<Map<String, dynamic>> _preferencesReference(String userId) {
    _validateDocumentId(userId, 'userId');

    return _firestore
        .collection('users')
        .doc(userId)
        .collection('notification_preferences')
        .doc('settings');
  }

  @override
  Future<void> saveDevice({
    required String userId,
    required NotificationDeviceModel device,
  }) async {
    final reference = _deviceReference(
      userId: userId,
      deviceId: device.deviceId,
    );

    await _firestore.runTransaction<void>((transaction) async {
      final snapshot = await transaction.get(reference);
      final data = <String, dynamic>{
        'deviceId': device.deviceId,
        'fcmToken': device.fcmToken,
        'platform': device.platform,
        'enabled': device.enabled,
        'updatedAt': FieldValue.serverTimestamp(),
        'lastSeenAt': FieldValue.serverTimestamp(),
      };

      // createdAt is assigned once and is not reset when an FCM token changes.
      if (!snapshot.exists) {
        data['createdAt'] = FieldValue.serverTimestamp();
      }

      transaction.set(reference, data, SetOptions(merge: true));
    });
  }

  @override
  Future<void> disableDevice({
    required String userId,
    required String deviceId,
  }) async {
    final reference = _deviceReference(userId: userId, deviceId: deviceId);

    await _firestore.runTransaction<void>((transaction) async {
      final snapshot = await transaction.get(reference);
      if (!snapshot.exists) return;

      transaction.update(reference, {
        'enabled': false,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<NotificationPreferencesModel?> getPreferences({
    required String userId,
  }) async {
    final snapshot = await _preferencesReference(userId).get();
    final data = snapshot.data();

    if (!snapshot.exists || data == null) return null;
    return NotificationPreferencesModel.fromMap(data);
  }

  @override
  Future<void> savePreferences({
    required String userId,
    required NotificationPreferencesModel preferences,
  }) async {
    await _preferencesReference(
      userId,
    ).set(preferences.toMap(), SetOptions(merge: true));
  }

  void _validateDocumentId(String value, String fieldName) {
    if (value.trim().isEmpty || value.contains('/')) {
      throw ArgumentError.value(value, fieldName, 'Debe ser un ID válido.');
    }
  }
}
