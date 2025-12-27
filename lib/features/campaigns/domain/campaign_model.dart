class Campaign {
  final int id;
  final String name;
  final String type;
  final String? description;
  final String status;
  final DateTime? startDate;
  final DateTime? endDate;
  final int progress;
  final int? tasksCount;
  final int? completedTasksCount;

  const Campaign({
    required this.id,
    required this.name,
    required this.type,
    this.description,
    required this.status,
    this.startDate,
    this.endDate,
    required this.progress,
    this.tasksCount,
    this.completedTasksCount,
  });

  factory Campaign.fromJson(Map<String, dynamic> json) {
    return Campaign(
      id: json['id'],
      name: json['name'],
      type: json['type'],
      description: json['description'],
      status: json['status'],
      startDate: json['start_date'] != null
          ? DateTime.parse(json['start_date'])
          : null,
      endDate: json['end_date'] != null
          ? DateTime.parse(json['end_date'])
          : null,
      progress: json['progress'] ?? 0,
      tasksCount: json['tasks_count'],
      completedTasksCount: json['completed_tasks_count'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'type': type,
      'description': description,
      'status': status,
      'start_date': startDate?.toIso8601String(),
      'end_date': endDate?.toIso8601String(),
      'progress': progress,
    };
  }
}
