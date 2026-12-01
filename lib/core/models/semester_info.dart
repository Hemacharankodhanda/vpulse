import 'package:flutter/foundation.dart';

@immutable
class SemesterInfo {
  final String id;
  final String name;

  const SemesterInfo({
    required this.id,
    required this.name,
  });

  factory SemesterInfo.fromJson(Map<String, dynamic> json) => SemesterInfo(
        id: (json['id'] as String?) ?? '',
        name: (json['name'] as String?) ?? '',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SemesterInfo && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => '$name ($id)';
}
