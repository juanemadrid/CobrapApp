// lib/services/firestore_counts.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class FirestoreCounts {
  FirestoreCounts._();
  static final _db = FirebaseFirestore.instance;

  static Future<int> collectionCount(String path) async {
    final agg = await _db.collection(path).count().get();
    return agg.count ?? 0;
    // en Android/iOS devueltos como int
  }

  static Future<int> morososCount() async {
    final now = Timestamp.fromDate(DateTime.now());
    final q = _db
        .collection('cuotas')
        .where('pagado', isEqualTo: false)
        .where('fecha', isLessThan: now);
    final agg = await q.count().get();
    return agg.count ?? 0;
  }
}
