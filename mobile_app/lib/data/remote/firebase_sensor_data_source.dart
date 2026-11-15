import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../core/constants/firebase_constants.dart';
import '../../core/errors/exceptions.dart';
import '../models/sensor_reading_model.dart';

/// Live and historical sensor data in Cloud Firestore.
///
/// The ESP32 may overwrite `tanks/{tankId}` every few seconds. History and
/// phone uploads live under `tanks/{tankId}/readings/{uuid}`. Either path is
/// enough for the dashboard — the parent tank document is often a virtual
/// placeholder that only exists to hold the sub-collection.
class FirebaseSensorDataSource {
  const FirebaseSensorDataSource();

  bool get isConfigured => Firebase.apps.isNotEmpty;

  DocumentReference<Map<String, dynamic>> _latest(String tankId) {
    return FirebaseFirestore.instance
        .collection(FirestoreCollections.tanks)
        .doc(tankId);
  }

  CollectionReference<Map<String, dynamic>> _readings(String tankId) {
    return _latest(tankId).collection(FirestoreCollections.readings);
  }

  /// Live feed from the tank document and/or the newest readings row.
  ///
  /// Listening only to `tanks/{tankId}` misses data when that document is
  /// virtual (sub-collections exist, but the parent has no fields). The
  /// readings query covers that case and still receives ESP32 history uploads.
  Stream<SensorReadingModel> watchLatest(String tankId) {
    late final StreamController<SensorReadingModel> controller;
    StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? tankSub;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? readingsSub;

    controller = StreamController<SensorReadingModel>(
      onListen: () {
        tankSub = _latest(tankId).snapshots().listen((doc) {
          if (!doc.exists) return;
          final data = doc.data();
          if (data == null) return;
          _addReading(controller, data, id: doc.id);
        }, onError: controller.addError);

        readingsSub = _readings(tankId)
            .orderBy('recorded_at', descending: true)
            .limit(1)
            .snapshots()
            .listen((snapshot) {
              if (snapshot.docs.isEmpty) return;
              final doc = snapshot.docs.first;
              _addReading(controller, doc.data(), id: doc.id);
            }, onError: controller.addError);
      },
      onCancel: () async {
        await tankSub?.cancel();
        await readingsSub?.cancel();
      },
    );

    return controller.stream;
  }

  Future<void> upload(SensorReadingModel reading) async {
    try {
      await _readings(
        reading.tankId,
      ).doc(reading.uuid).set(reading.toFirestore());
    } on FirebaseException catch (error) {
      throw ServerException(error.message ?? 'Firestore upload failed.');
    }
  }

  Future<void> uploadBatch(List<SensorReadingModel> readings) async {
    if (readings.isEmpty) return;

    try {
      final batch = FirebaseFirestore.instance.batch();
      for (final reading in readings) {
        batch.set(
          _readings(reading.tankId).doc(reading.uuid),
          reading.toFirestore(),
        );
      }
      await batch.commit();
    } on FirebaseException catch (error) {
      throw ServerException(error.message ?? 'Firestore batch upload failed.');
    }
  }

  Future<List<SensorReadingModel>> fetchRecent(
    String tankId, {
    int limit = 50,
  }) async {
    try {
      final snapshot = await _readings(tankId)
          .orderBy('recorded_at', descending: true)
          .limit(limit)
          .get();

      return snapshot.docs
          .map(
            (doc) => SensorReadingModel.fromFirestore(doc.data(), id: doc.id),
          )
          .toList();
    } on FirebaseException catch (error) {
      throw ServerException(error.message ?? 'Firestore fetch failed.');
    } on ParsingException {
      rethrow;
    }
  }

  void _addReading(
    StreamController<SensorReadingModel> controller,
    Map<String, dynamic> data, {
    required String id,
  }) {
    if (controller.isClosed) return;
    try {
      controller.add(SensorReadingModel.fromFirestore(data, id: id));
    } on ParsingException catch (error) {
      controller.addError(error);
    }
  }
}
