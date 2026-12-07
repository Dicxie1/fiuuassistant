import 'package:timezone/data/latest_all.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

/// Centralizes local calendar calculations around the timezone saved in the
/// user's notification preferences. DateTimes passed here represent instants.
abstract final class UserTimeZone {
  static const String defaultName = 'America/Managua';
  static const Set<String> supportedNames = {
    'America/Managua',
    'America/Costa_Rica',
    'America/Guatemala',
    'America/Honduras',
    'America/El_Salvador',
    'America/Panama',
    'America/Mexico_City',
    'America/Bogota',
    'America/Lima',
    'America/Santiago',
    'America/Argentina/Buenos_Aires',
    'America/New_York',
    'UTC',
  };
  static bool _databaseInitialized = false;

  static String normalize(String? name) {
    final normalized = name?.trim();
    return supportedNames.contains(normalized) ? normalized! : defaultName;
  }

  static void _ensureDatabaseInitialized() {
    if (_databaseInitialized) return;
    timezone_data.initializeTimeZones();
    _databaseInitialized = true;
  }

  static timezone.Location _location(String? name) {
    _ensureDatabaseInitialized();
    final normalized = normalize(name);
    try {
      return timezone.getLocation(normalized);
    } catch (_) {
      return timezone.getLocation(defaultName);
    }
  }

  static DateTime localDateTime(DateTime instant, String? name) {
    return timezone.TZDateTime.from(instant.toUtc(), _location(name));
  }

  static String dateKey(DateTime instant, String? name) {
    final local = localDateTime(instant, name);
    final year = local.year.toString().padLeft(4, '0');
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }
}
