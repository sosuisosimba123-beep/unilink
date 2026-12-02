import '../models/schedule_model.dart';

class TimetableConflict {
  final String type; // 'Venue Clash' or 'Lecturer Double-Booking'
  final String description;
  final ScheduleModel sessionA;
  final ScheduleModel sessionB;

  TimetableConflict({
    required this.type,
    required this.description,
    required this.sessionA,
    required this.sessionB,
  });
}

class TimetableConflictDetector {
  static List<TimetableConflict> detectConflicts(List<ScheduleModel> schedules) {
    List<TimetableConflict> conflicts = [];

    for (int i = 0; i < schedules.length; i++) {
      for (int j = i + 1; j < schedules.length; j++) {
        final a = schedules[i];
        final b = schedules[j];

        // Must be on the same day
        if (a.dayOfWeek.trim().toLowerCase() != b.dayOfWeek.trim().toLowerCase()) {
          continue;
        }

        final startA = _toMinutes(a.startTime);
        final endA = _toMinutes(a.endTime);
        final startB = _toMinutes(b.startTime);
        final endB = _toMinutes(b.endTime);

        // Check time overlap
        bool isOverlapping = startA < endB && startB < endA;
        if (!isOverlapping) continue;

        // 1. Venue Clash (same non-empty venue)
        if (a.venue.trim().isNotEmpty &&
            b.venue.trim().isNotEmpty &&
            a.venue.trim().toLowerCase() == b.venue.trim().toLowerCase()) {
          conflicts.add(TimetableConflict(
            type: 'Venue Clash',
            description: 'Venue "${a.venue}" is double-booked on ${a.dayOfWeek} between ${a.courseCode} (${a.startTime}-${a.endTime}) and ${b.courseCode} (${b.startTime}-${b.endTime}).',
            sessionA: a,
            sessionB: b,
          ));
        }

        // 2. Lecturer Double-Booking (same instructor)
        if (a.instructor.trim().isNotEmpty &&
            b.instructor.trim().isNotEmpty &&
            _instructorsOverlap(a.instructor, b.instructor)) {
          conflicts.add(TimetableConflict(
            type: 'Lecturer Double-Booking',
            description: 'Instructor "${a.instructor}" is scheduled for two classes on ${a.dayOfWeek}: ${a.courseCode} (${a.startTime}-${a.endTime}) and ${b.courseCode} (${b.startTime}-${b.endTime}).',
            sessionA: a,
            sessionB: b,
          ));
        }
      }
    }

    return conflicts;
  }

  static int _toMinutes(String timeStr) {
    try {
      final parts = timeStr.split(':');
      return int.parse(parts[0]) * 60 + int.parse(parts[1]);
    } catch (e) {
      return 0;
    }
  }

  static bool _instructorsOverlap(String instA, String instB) {
    final listA = instA.split(',').map((e) => e.trim().toLowerCase()).toList();
    final listB = instB.split(',').map((e) => e.trim().toLowerCase()).toList();
    for (var i in listA) {
      if (listB.contains(i)) return true;
    }
    return false;
  }
}
