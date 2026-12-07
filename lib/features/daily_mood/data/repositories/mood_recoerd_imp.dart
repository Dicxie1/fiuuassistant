import 'package:cloud_firestore/cloud_firestore.dart';
import '../../domain/entities/mood_record.dart';
import '../../domain/repositories/mood_repository.dart';
import '../models/mood_record_model.dart';

class MoodRecoerdImp implements MoodRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  //Helpers para apuntar a la colleción correcta
  CollectionReference<Map<String, dynamic>> _userMoodsCollection(
    String userId,
  ) {
    return _firestore.collection('moods').doc(userId).collection('moods');
  }

  @override
  Future<void> saveMood(MoodRecord mood) async {
    final model = MoodRecordModel(
      id: mood.id,
      userId: mood.userId,
      emotion: mood.emotion,
      intensity: mood.intensity,
      note: mood.note,
      createdAt: mood.createdAt,
    );
    final data = model.toMap();
    // Functions use this timestamp to evaluate recent emotional signals. Keep
    // it server-generated so a wrong device clock cannot move the 48 h window.
    data['createdAt'] = FieldValue.serverTimestamp();
    await _userMoodsCollection(mood.userId).add(data);
  }

  @override
  Stream<List<MoodRecord>> getMoodHistory(String userId) {
    return _userMoodsCollection(
      userId,
    ).orderBy('createdAt', descending: true).snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        return MoodRecordModel.fromMap(doc.data(), doc.id);
      }).toList();
    });
  }
}
