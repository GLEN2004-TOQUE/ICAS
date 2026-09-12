/// Firestore paths and Cloud Messaging topic names for the future backend.
///
/// Firebase is deliberately NOT initialised anywhere in this prototype: there
/// are no `google-services.json` / `firebase_options.dart` files yet, and the
/// app must start without them. These names exist so the sync service and the
/// remote data sources can be written against a stable structure today.
///
/// Planned Firestore layout:
///
///   users/{uid}
///   tanks/{tankId}
///   tanks/{tankId}/readings/{uuid}
///   tanks/{tankId}/alerts/{uuid}
///   tanks/{tankId}/molting_events/{uuid}
class FirestoreCollections {
  const FirestoreCollections._();

  static const String users = 'users';
  static const String tanks = 'tanks';

  /// Sub-collections stored underneath a tank document.
  static const String readings = 'readings';
  static const String alerts = 'alerts';
  static const String moltingEvents = 'molting_events';

  static String tankDoc(String tankId) => '$tanks/$tankId';
  static String readingsPath(String tankId) => '${tankDoc(tankId)}/$readings';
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
