import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/firebase_constants.dart';
import '../../core/errors/exceptions.dart';
import '../../domain/entities/sensor_reading.dart';
import '../models/sensor_reading_model.dart';

/// Live and historical sensor data in Cloud Firestore.
///
/// The ESP32 overwrites `tanks/{tankId}` with the latest measurement so the
/// dashboard can stay current. That document is not the archive. Hourly
/// samples are created once under `tanks/{tankId}/readings/{uuid}`, and the
/// 8-hour research slots are created once under
/// `tanks/{tankId}/research_collections/{uuid}`.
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

  CollectionReference<Map<String, dynamic>> _research(String tankId) {
    return _latest(
      tankId,
    ).collection(FirestoreCollections.researchCollections);
  }

  /// Live tank snapshot, plus the newest hourly document when one is created.
  Stream<SensorReadingModel> watchLatest(String tankId) {
    late final StreamController<SensorReadingModel> controller;
    StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? tankSub;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? readingsSub;

    controller = StreamController<SensorReadingModel>(
      onListen: () {
        tankSub = _latest(tankId).snapshots().listen((doc) {
          if (!doc.exists) return;
          final data = doc.data();
          if (data == null || data.isEmpty) return;
          _addReading(
            controller,
            data,
            id: 'live_$tankId',
            recordKind: ReadingRecordKind.live,
          );
        }, onError: controller.addError);

        readingsSub = _readings(tankId)
            .orderBy('recorded_at', descending: true)
            .limit(1)
            .snapshots()
            .listen((snapshot) {
              if (snapshot.docs.isEmpty) return;
              final doc = snapshot.docs.first;
              _addReading(
                controller,
                doc.data(),
                id: doc.id,
                recordKind: ReadingRecordKind.hourly,
              );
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

  /// Hourly documents for [tankId], newest first.
  ///
  /// Each document is one stored measurement. This does not fill hours the
  /// ESP32 never wrote.
  Future<List<SensorReadingModel>> fetchReadings(
    String tankId, {
    int limit = AppLimits.firestoreHistoryLimit,
  }) {
    return _fetchCollection(
      _readings(tankId),
      fallbackKind: ReadingRecordKind.hourly,
      limit: limit,
    );
  }

  /// Eight-hour research documents for [tankId], newest first.
  Future<List<SensorReadingModel>> fetchResearchCollections(
    String tankId, {
    int limit = 100,
  }) {
    return _fetchCollection(
      _research(tankId),
      fallbackKind: ReadingRecordKind.research,
      limit: limit,
    );
  }

  Future<List<SensorReadingModel>> fetchRecent(
    String tankId, {
    int limit = 50,
  }) {
    return fetchReadings(tankId, limit: limit);
  }

  Future<List<SensorReadingModel>> _fetchCollection(
    CollectionReference<Map<String, dynamic>> collection, {
    required String fallbackKind,
    required int limit,
  }) async {
    try {
      final snapshot = await collection
          .orderBy('recorded_at', descending: true)
          .limit(limit)
          .get();

      final readings = <SensorReadingModel>[];
      for (final doc in snapshot.docs) {
        try {
          readings.add(
            SensorReadingModel.fromFirestore(
              doc.data(),
              id: doc.id,
              recordKind: fallbackKind,
            ),
          );
        } on ParsingException {
          continue;
        }
      }
      return readings;
    } on FirebaseException catch (error) {
      throw ServerException(error.message ?? 'Firestore fetch failed.');
    }
  }

  void _addReading(
    StreamController<SensorReadingModel> controller,
    Map<String, dynamic> data, {
    required String id,
    required String recordKind,
  }) {
    if (controller.isClosed) return;
    try {
      controller.add(
        SensorReadingModel.fromFirestore(
          data,
          id: id,
          recordKind: recordKind,
        ),
      );
    } on ParsingException catch (error) {
      controller.addError(error);
    }
  }
}
