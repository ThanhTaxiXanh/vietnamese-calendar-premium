enum NoteType { note, todo, importantDate }

extension NoteTypeLabel on NoteType {
  String get label {
    switch (this) {
      case NoteType.note:
        return 'Ghi chú';
      case NoteType.todo:
        return 'Việc cần làm';
      case NoteType.importantDate:
        return 'Ngày quan trọng';
    }
  }

  static NoteType fromName(String? name) => NoteType.values.firstWhere(
      (e) => e.name == name,
      orElse: () => NoteType.note);
}

/// A note, to-do item or important date in the notebook (Sổ tay).
class NoteItem {
  final String id;
  final String title;
  final String content;
  final NoteType type;
  final bool isDone;
  final String? dueDate; // ISO yyyy-MM-dd
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final int version;

  const NoteItem({
    required this.id,
    required this.title,
    this.content = '',
    this.type = NoteType.note,
    this.isDone = false,
    this.dueDate,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.version = 1,
  });

  bool get isDeleted => deletedAt != null;

  NoteItem copyWith({
    String? title,
    String? content,
    NoteType? type,
    bool? isDone,
    String? dueDate,
    bool clearDueDate = false,
    DateTime? updatedAt,
    DateTime? deletedAt,
    int? version,
  }) =>
      NoteItem(
        id: id,
        title: title ?? this.title,
        content: content ?? this.content,
        type: type ?? this.type,
        isDone: isDone ?? this.isDone,
        dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        deletedAt: deletedAt ?? this.deletedAt,
        version: version ?? this.version,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'content': content,
        'type': type.name,
        'is_done': isDone ? 1 : 0,
        'due_date': dueDate,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
        'deleted_at': deletedAt?.millisecondsSinceEpoch,
        'version': version,
      };

  factory NoteItem.fromMap(Map<String, dynamic> map) => NoteItem(
        id: map['id'] as String,
        title: map['title'] as String? ?? '',
        content: map['content'] as String? ?? '',
        type: NoteTypeLabel.fromName(map['type'] as String?),
        isDone: (map['is_done'] as int? ?? 0) == 1,
        dueDate: map['due_date'] as String?,
        createdAt: DateTime.fromMillisecondsSinceEpoch(
            map['created_at'] as int? ?? 0),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(
            map['updated_at'] as int? ?? 0),
        deletedAt: map['deleted_at'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(map['deleted_at'] as int),
        version: map['version'] as int? ?? 1,
      );

  Map<String, dynamic> toJson() => toMap();
  factory NoteItem.fromJson(Map<String, dynamic> json) => NoteItem.fromMap(json);
}
