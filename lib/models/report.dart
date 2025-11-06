// lib/models/report.dart
class Report {
  final String title;
  final String description;
  final String? attachmentPath; // local file path if provided
  final bool anonymous;

  Report({
    required this.title,
    required this.description,
    this.attachmentPath,
    this.anonymous = true,
  });

  Map<String, dynamic> toJson() => {
        "title": title,
        "description": description,
        "attachment": attachmentPath != null ? "<attachment included>" : null,
        "anonymous": anonymous,
        "timestamp": DateTime.now().toUtc().toIso8601String(),
      };
}
