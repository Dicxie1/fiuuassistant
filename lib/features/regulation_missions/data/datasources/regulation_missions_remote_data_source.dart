import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/rendering.dart';
import '../../domain/entities/regulation_mission.dart';
import '../../domain/entities/user_daily_missions.dart';
import 'regulation_missions_bank.dart';
import '../../../../core/time/user_time_zone.dart';

class RegulationMissionsRemoteDataSource {
  final FirebaseFirestore _firestore;
  RegulationMissionsRemoteDataSource(this._firestore);
  CollectionReference<Map<String, dynamic>> get _missionsCatalog =>
      _firestore.collection('regulation_missions');
  Future<String> _getTodayDateString(String userId) async {
    final preferences = await _firestore
        .collection('users')
        .doc(userId)
        .collection('notification_preferences')
        .doc('settings')
        .get();
    final rawTimeZoneName = preferences.data()?['timezone'];
    final timeZoneName = UserTimeZone.normalize(
      rawTimeZoneName is String ? rawTimeZoneName : null,
    );
    return UserTimeZone.dateKey(DateTime.now().toUtc(), timeZoneName);
  }

  DocumentReference<Map<String, dynamic>> _dateDoc(String userId, String date) {
    return _firestore
        .collection('user_regulation_missions')
        .doc(userId)
        .collection('dates')
        .doc(date);
  }

  Future<List<RegulationMission>> getAvailableBackMission() async {
    try {
      final snapshot = await _missionsCatalog.get();
      if (snapshot.docs.isNotEmpty) {
        return snapshot.docs
            .map((doc) => RegulationMission.fromJson(doc.data()))
            .toList();
      } else {
        await seedMissionsIfEmpty();
      }
    } catch (e) {
      debugPrint(
        '⚠️ Error al cargar misiones dinámicas de Firestore (usando fallback local): $e',
      );
    }
    return RegulationMissionsBank.allMission;
  }

  Future<void> seedMissionsIfEmpty() async {
    try {
      final snapshot = await _missionsCatalog.limit(1).get();
      if (snapshot.docs.isEmpty) {
        final batch = _firestore.batch();
        for (final mission in RegulationMissionsBank.allMission) {
          final docRef = _missionsCatalog.doc(mission.id);
          batch.set(docRef, mission.toJson());
        }
        await batch.commit();
        debugPrint(
          'Catálogoa de missiones de regulación inicializado en Firebase',
        );
      }
    } catch (e) {
      debugPrint('No se pudo sembrar el catalogo de missiones $e');
    }
  }

  Future<void> saveCatalogMission(RegulationMission mission) async {
    await _missionsCatalog
        .doc(mission.id)
        .set(mission.toJson(), SetOptions(merge: true));
  }

  Future<void> deleteCatalogMission(String missiondId) async {
    await _missionsCatalog.doc(missiondId).delete();
  }

  Future<UserDailyMissions> getTodayMission(String userId) async {
    final today = await _getTodayDateString(userId);
    final docRef = _dateDoc(userId, today);
    final doc = await docRef.get();
    if (doc.exists && doc.data() != null) {
      return UserDailyMissions.fromJson(doc.data()!);
    }
    final dynamicBack = await getAvailableBackMission();
    final seltectedMission = _pickRandomMissions(dynamicBack, today, count: 3);
    final dailyMissions = UserDailyMissions(
      userId: userId,
      date: today,
      items: seltectedMission.map((m) => DailyMissionItem(mission: m)).toList(),
    );
    await docRef.set(dailyMissions.toJson(), SetOptions(merge: true));
    return dailyMissions;
  }

  List<RegulationMission> _pickRandomMissions(
    List<RegulationMission> available,
    String seedDate, {
    int count = 3,
  }) {
    final list = List<RegulationMission>.from(available);
    final random = Random(seedDate.hashCode);
    list.shuffle(random);
    return list.take(count).toList();
  }

  Future<UserDailyMissions> updateMissionsStatus(
    String userId,
    String missionId,
    bool isCompleted,
  ) async {
    final current = await getTodayMission(userId);

    final updatedItems = current.items.map((item) {
      if (item.mission.id == missionId) {
        return item.copyWith(
          isCompleted: isCompleted,
          completedAt: isCompleted ? DateTime.now().toUtc() : null,
        );
      }
      return item;
    }).toList();
    final update = UserDailyMissions(
      userId: userId,
      // Keep the date selected by getTodayMission. If the operation crosses
      // local midnight, do not write yesterday's items into tomorrow's doc.
      date: current.date,
      items: updatedItems,
    );
    await _dateDoc(
      userId,
      current.date,
    ).set(update.toJson(), SetOptions(merge: true));
    return update;
  }

  Stream<List<UserDailyMissions>> getMissionsHistory(String userId) {
    return _firestore
        .collection('user_regulation_missions')
        .doc(userId)
        .collection('dates')
        .orderBy('date', descending: true)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) => UserDailyMissions.fromJson(doc.data()))
              .toList();
        });
  }
}
