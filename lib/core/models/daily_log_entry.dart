/// Everyday 2027 activity, event, and location visited entry.
class DailyLogEntry {
  const DailyLogEntry({
    required this.id,
    required this.dateUtc,
    required this.activityTitle,
    required this.eventType,
    this.location = '',
    this.note = '',
    this.linkedTransactionId,
    this.synced = 0,
  });

  final String id;
  final String dateUtc;
  final String activityTitle;
  final String eventType;
  final String location;
  final String note;
  final String? linkedTransactionId;
  final int synced;

  Map<String, Object?> toMap() => {
    'id': id,
    'date_utc': dateUtc,
    'activity_title': activityTitle,
    'event_type': eventType,
    'location': location,
    'note': note,
    'linked_transaction_id': linkedTransactionId,
    'synced': synced,
  };

  static DailyLogEntry fromMap(Map<String, Object?> map) {
    return DailyLogEntry(
      id: map['id'] as String,
      dateUtc: map['date_utc'] as String,
      activityTitle: map['activity_title'] as String,
      eventType: (map['event_type'] as String?) ?? 'Personal',
      location: (map['location'] as String?) ?? '',
      note: (map['note'] as String?) ?? '',
      linkedTransactionId: map['linked_transaction_id'] as String?,
      synced: (map['synced'] as int?) ?? 0,
    );
  }
}
