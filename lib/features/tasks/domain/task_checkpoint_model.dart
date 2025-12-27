class TaskCheckpoint {
  final int id;
  final int taskId;
  final String title;
  final String type; // checkbox, text, photo, measurement, location
  final bool isRequired;
  final String status; // pending, completed
  final DateTime? completedAt;
  final int? completedBy;
  final Map<String, dynamic>? data;

  const TaskCheckpoint({
    required this.id,
    required this.taskId,
    required this.title,
    required this.type,
    required this.isRequired,
    required this.status,
    this.completedAt,
    this.completedBy,
    this.data,
  });

  factory TaskCheckpoint.fromJson(Map<String, dynamic> json) {
    return TaskCheckpoint(
      id: json['id'],
      taskId: json['task_id'],
      title: json['title'],
      type: json['type'],
      isRequired: json['is_required'] == 1 || json['is_required'] == true,
      status: json['status'],
      completedAt: json['completed_at'] != null
          ? DateTime.parse(json['completed_at'])
          : null,
      completedBy: json['completed_by'],
      data: json['data'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'task_id': taskId,
      'title': title,
      'type': type,
      'is_required': isRequired,
      'status': status,
      'completed_at': completedAt?.toIso8601String(),
      'completed_by': completedBy,
      'data': data,
    };
  }
}
