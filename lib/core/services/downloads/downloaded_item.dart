import 'package:flutter/foundation.dart';

enum DownloadCategory {
  materials,
  passes,
}

@immutable
class DownloadedItem {
  final String id;
  final String title;
  final String subtitle;
  final String courseName;
  final String fileName;
  final String filePath;
  final DownloadCategory category;
  final int sizeBytes;
  final DateTime downloadedAt;

  const DownloadedItem({
    required this.id,
    required this.title,
    required this.subtitle,
    this.courseName = '',
    required this.fileName,
    required this.filePath,
    required this.category,
    required this.sizeBytes,
    required this.downloadedAt,
  });

  factory DownloadedItem.fromJson(Map<String, dynamic> json) {
    final catStr = (json['category'] as String?) ?? 'materials';
    final category = catStr == 'passes'
        ? DownloadCategory.passes
        : DownloadCategory.materials;

    return DownloadedItem(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      subtitle: (json['subtitle'] as String?) ?? '',
      courseName: (json['courseName'] as String?) ?? '',
      fileName: (json['fileName'] as String?) ?? 'file.pdf',
      filePath: (json['filePath'] as String?) ?? '',
      category: category,
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      downloadedAt: DateTime.tryParse(
            (json['downloadedAt'] as String?) ?? '',
          ) ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'subtitle': subtitle,
        if (courseName.isNotEmpty) 'courseName': courseName,
        'fileName': fileName,
        'filePath': filePath,
        'category': category.name,
        'sizeBytes': sizeBytes,
        'downloadedAt': downloadedAt.toIso8601String(),
      };

  String get formattedSize {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) {
      return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}
