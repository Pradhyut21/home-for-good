import 'package:flutter/material.dart';
import 'package:mapsreimagined/theme.dart';

/// Represents a property being inspected (e.g., an apartment or house)
class PropertyModel {
  final String id;
  final String name;
  final String address;
  final double? lat; // latitude
  final double? lng; // longitude
  final String? image; // hero/banner image asset path
  final List<RoomModel> rooms;
  final double riskScore; // 0-100
  final DateTime lastUpdated;

  const PropertyModel({
    required this.id,
    required this.name,
    required this.address,
    this.lat,
    this.lng,
    this.image,
    required this.rooms,
    required this.riskScore,
    required this.lastUpdated,
  });

  PropertyModel copyWith({
    String? id,
    String? name,
    String? address,
    double? lat,
    double? lng,
    String? image,
    List<RoomModel>? rooms,
    double? riskScore,
    DateTime? lastUpdated,
  }) => PropertyModel(
        id: id ?? this.id,
        name: name ?? this.name,
        address: address ?? this.address,
        lat: lat ?? this.lat,
        lng: lng ?? this.lng,
        image: image ?? this.image,
        rooms: rooms ?? this.rooms,
        riskScore: riskScore ?? this.riskScore,
        lastUpdated: lastUpdated ?? this.lastUpdated,
      );
}

/// Room within a property
class RoomModel {
  final String id;
  final String name; // e.g., Kitchen, Bedroom 1
  final List<FindingModel> findings;

  const RoomModel({required this.id, required this.name, required this.findings});
}

/// Finding/defect captured during inspection
class FindingModel {
  final String id;
  final String title; // e.g., "Damp patch near window"
  final String? notes;
  final List<DefectTag> tags; // e.g., [DefectTag.leak]
  final Severity severity;
  final List<MediaItem> media; // images/videos
  final List<CommentModel> comments;
  final List<TaskModel> tasks;

  const FindingModel({
    required this.id,
    required this.title,
    this.notes,
    required this.tags,
    required this.severity,
    required this.media,
    this.comments = const [],
    this.tasks = const [],
  });
}

/// Media item associated with a finding
class MediaItem {
  final String id;
  final String path; // for now using asset or network path
  final String type; // image/video
  final Map<String, dynamic>? metadata; // e.g., labels

  const MediaItem({required this.id, required this.path, required this.type, this.metadata});
}

/// Severity scale used in scoring
enum Severity { low, medium, high }

/// Tags representing defect categories
enum DefectTag {
  crack,
  leak,
  damp,
  wiring,
  finishing,
  structural,
  ok,
}

extension SeverityX on Severity {
  Color get color => switch (this) {
        Severity.low => AppColors.success,
        Severity.medium => AppColors.warning,
        Severity.high => AppColors.danger,
      };
}

/// Comment on a finding, used for collaboration
class CommentModel {
  final String id;
  final String author; // free text for now
  final String text;
  final DateTime createdAt;
  const CommentModel({required this.id, required this.author, required this.text, required this.createdAt});
}

/// Task assigned for remediation/repair
class TaskModel {
  final String id;
  final String title;
  final String? assignee; // free text name/company
  final DateTime? dueDate;
  final TaskStatus status;
  const TaskModel({required this.id, required this.title, this.assignee, this.dueDate, this.status = TaskStatus.open});

  TaskModel copyWith({String? title, String? assignee, DateTime? dueDate, TaskStatus? status}) =>
      TaskModel(id: id, title: title ?? this.title, assignee: assignee ?? this.assignee, dueDate: dueDate ?? this.dueDate, status: status ?? this.status);
}

enum TaskStatus { open, done }

// === Predictive insights helpers (simple heuristics without backend) ===
extension FindingInsights on FindingModel {
  /// Estimated repair cost in USD using a simple heuristic
  double get estimatedCost {
    double base = switch (severity) { Severity.high => 1200, Severity.medium => 600, Severity.low => 200 };
    for (final t in tags) {
      switch (t) {
        case DefectTag.structural:
          base *= 1.6;
          break;
        case DefectTag.leak:
        case DefectTag.damp:
          base *= 1.3;
          break;
        case DefectTag.wiring:
          base *= 1.4;
          break;
        case DefectTag.finishing:
          base *= 0.8;
          break;
        case DefectTag.crack:
          base *= 1.1;
          break;
        case DefectTag.ok:
          base *= 0.5;
          break;
      }
    }
    return base.clamp(50, 10000).toDouble();
  }

  /// Failure probability (chance issue worsens without remediation) 0..1
  double get failureProbability {
    double p = switch (severity) { Severity.high => 0.75, Severity.medium => 0.45, Severity.low => 0.2 };
    for (final t in tags) {
      switch (t) {
        case DefectTag.structural:
          p += 0.15;
          break;
        case DefectTag.leak:
        case DefectTag.damp:
          p += 0.1;
          break;
        case DefectTag.wiring:
          p += 0.12;
          break;
        case DefectTag.crack:
          p += 0.05;
          break;
        case DefectTag.finishing:
        case DefectTag.ok:
          p -= 0.05;
          break;
      }
    }
    return p.clamp(0.02, 0.98);
  }
}

extension PropertyInsights on PropertyModel {
  double get estimatedTotalCost => rooms.expand((r) => r.findings).fold(0.0, (sum, f) => sum + f.estimatedCost);
  double get averageFailureProbability {
    final fs = rooms.expand((r) => r.findings).toList();
    if (fs.isEmpty) return 0.0;
    return fs.fold<double>(0, (sum, f) => sum + f.failureProbability) / fs.length;
  }
}
