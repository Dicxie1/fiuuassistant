
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

abstract interface class NotificationDeviceIdentityDataSource {
  Future<String> getOrCreateDeviceId();

  Future<String?> getDeviceId();
}

class NotificationDeviceIdentityDataSourceImpl
    implements NotificationDeviceIdentityDataSource {
  static const String _deviceIdKey = 'notifications_device_id';

  final SharedPreferences _preferences;
  final Uuid _uuid;

  NotificationDeviceIdentityDataSourceImpl({
    required SharedPreferences preferences,
    Uuid uuid = const Uuid(),
  })  : _preferences = preferences,
        _uuid = uuid;

  @override
  Future<String> getOrCreateDeviceId() async {
    final existingId = await getDeviceId();

    if (existingId != null && existingId.isNotEmpty) {
      return existingId;
    }

    final newId = _uuid.v4();

    final saved = await _preferences.setString(
      _deviceIdKey,
      newId,
    );

    if (!saved) {
      throw StateError(
        'No fue posible guardar el identificador del dispositivo.',
      );
    }

    return newId;
  }

  @override
  Future<String?> getDeviceId() async {
    return _preferences.getString(_deviceIdKey);
  }
}
