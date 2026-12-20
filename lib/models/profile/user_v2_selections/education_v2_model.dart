import 'package:torn_pda/models/json_values.dart';

class EducationV2 {
  final List<int>? complete;
  final CurrentEducation? current;

  EducationV2({
    required this.complete,
    this.current,
  });

  static EducationV2? fromJson(JsonReader json) {
    final current = json.block('current', CurrentEducation.fromJson);
    // Without a course means not enrolled
    if (current == null && json['current'] != null) return null;
    return EducationV2(
      complete: json['complete'] == null ? [] : json.values('complete', asInt),
      current: current,
    );
  }

  Map<String, dynamic> toJson() => {
        "complete": complete,
        "current": current?.toJson(),
      };
}

class CurrentEducation {
  final int? id;
  final int until;

  CurrentEducation({
    this.id,
    required this.until,
  });

  static CurrentEducation? fromJson(JsonReader json) {
    final until = json.integer('until', missing: 0);
    return until == null ? null : CurrentEducation(id: json.integer('id', missing: 0), until: until);
  }

  Map<String, dynamic> toJson() => {
        "id": id,
        "until": until,
      };
}
