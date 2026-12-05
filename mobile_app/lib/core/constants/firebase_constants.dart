/// Firestore paths and Cloud Messaging topic names.
///
/// Live ESP32 readings overwrite only the tank document:
///
///   tanks/tank_001
///
/// Each hour is a new document. A later hour never replaces an earlier one:
///
///   tanks/{tankId}/readings/{uuid}
///
/// The 8-hour research slots for 23 Nov 2026 through 6 Dec 2026 are separate
/// documents, so they stay distinguishable from the hourly series:
///
///   tanks/{tankId}/research_collections/{uuid}
///   tanks/{tankId}/alerts/{uuid}
///   tanks/{tankId}/molting_events/{uuid}
class FirestoreCollections {
  const FirestoreCollections._();

  static const String users = 'users';
  static const String tanks = 'tanks';

  /// Sub-collections stored underneath a tank document.
  static const String readings = 'readings';
  static const String researchCollections = 'research_collections';
  static const String alerts = 'alerts';
  static const String moltingEvents = 'molting_events';

  static String tankDoc(String tankId) => '$tanks/$tankId';
  static String readingsPath(String tankId) => '${tankDoc(tankId)}/$readings';
  static String researchCollectionsPath(String tankId) =>
      '${tankDoc(tankId)}/$researchCollections';
  static String alertsPath(String tankId) => '${tankDoc(tankId)}/$alerts';
  static String moltingEventsPath(String tankId) =>
      '${tankDoc(tankId)}/$moltingEvents';
}

/// Cloud Messaging topics this app will subscribe to once FCM is configured.
class FcmTopics {
  const FcmTopics._();

  static const String criticalAlerts = 'icas_critical_alerts';
  static const String moltingEvents = 'icas_molting_events';

  static String tankAlerts(String tankId) => 'icas_${tankId}_alerts';
}
