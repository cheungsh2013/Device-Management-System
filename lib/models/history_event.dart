enum EventType {
  repair,
  move,
  maintenance,
}

class HistoryEvent {
  final String title;
  final String description;
  final DateTime dateTime;
  final EventType type;

  const HistoryEvent({
    required this.title,
    required this.description,
    required this.dateTime,
    required this.type,
  });

  factory HistoryEvent.fromJson(Map<String, dynamic> json) {
    return HistoryEvent(
      title: json['title'] as String,
      description: json['description'] as String,
      dateTime: DateTime.parse(json['dateTime'] as String),
      type: EventType.values.firstWhere(
        (e) => e.toString() == 'EventType.${json['type']}',
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'description': description,
      'dateTime': dateTime.toIso8601String(),
      'type': type.toString().split('.').last,
    };
  }
} 