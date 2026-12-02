class TimetableHtmlParser {
  static List<Map<String, dynamic>> parseHtmlTimetable(String htmlContent) {
    List<Map<String, dynamic>> schedules = [];

    try {
      final tableRegex = RegExp(r'<table[^>]*id="table_\d+"[^>]*>([\s\S]*?)</table>', caseSensitive: false);
      final tableMatches = tableRegex.allMatches(htmlContent);

      for (var tableMatch in tableMatches) {
        final tableHtml = tableMatch.group(1) ?? '';

        // Extract group name from caption
        final captionRegex = RegExp(r'<span class="name">([^<]+)</span>', caseSensitive: false);
        final captionMatch = captionRegex.firstMatch(tableHtml);
        final groupCode = captionMatch?.group(1)?.trim() ?? 'GENERAL';

        // Extract time headers from thead
        final theadRegex = RegExp(r'<th class="xAxis"[^>]*>([^<]+)</th>', caseSensitive: false);
        final theadMatches = theadRegex.allMatches(tableHtml);
        List<String> timeSlots = theadMatches.map((m) => m.group(1)?.trim() ?? '').toList();

        // Extract rows by day of week
        final rowRegex = RegExp(r'<tr>\s*<th class="yAxis">([A-Za-z]+)</th>([\s\S]*?)</tr>', caseSensitive: false);
        final rowMatches = rowRegex.allMatches(tableHtml);

        for (var rowMatch in rowMatches) {
          final dayOfWeek = rowMatch.group(1)?.trim() ?? 'Monday';
          final rowBody = rowMatch.group(2) ?? '';

          final tdRegex = RegExp(r'<td[^>]*>([\s\S]*?)</td>', caseSensitive: false);
          final tdMatches = tdRegex.allMatches(rowBody);

          int slotIndex = 0;
          for (var tdMatch in tdMatches) {
            final cellContent = tdMatch.group(1) ?? '';
            if (cellContent.contains('---') || cellContent.contains('-x-') || cellContent.trim().isEmpty) {
              slotIndex++;
              continue;
            }

            if (slotIndex >= timeSlots.length) break;
            final timeSlot = timeSlots[slotIndex];
            final timeParts = timeSlot.split('-');
            final startTime = timeParts.isNotEmpty ? timeParts[0].trim() : '08:00';
            final endTime = timeParts.length > 1 ? timeParts[1].trim() : '09:00';

            final cleanedText = cellContent.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');
            final plainText = cleanedText.replaceAll(RegExp(r'<[^>]*>'), '').trim();

            if (plainText.isNotEmpty && !plainText.contains('---')) {
              final lines = plainText.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
              
              String courseCode = 'SUBJ 101';
              String courseName = lines.isNotEmpty ? lines.first : 'Course';
              String instructor = 'MoCU Lecturer';
              String venue = 'Main Campus';

              for (var line in lines) {
                if (line.contains(' - ')) {
                  final parts = line.split(' - ');
                  courseCode = parts[0].trim();
                  if (parts.length > 1) courseName = parts[1].trim();
                } else if (line.toUpperCase().startsWith('MR.') || line.toUpperCase().startsWith('DR.') || line.toUpperCase().startsWith('MS.') || line.toUpperCase().startsWith('PROF.')) {
                  instructor = line;
                } else if (line.toUpperCase().contains('LECTURE') || line.toUpperCase().contains('HALL') || line.toUpperCase().contains('THEATRE') || line.toUpperCase().contains('SR ')) {
                  venue = line;
                }
              }

              schedules.add({
                'group_code': groupCode,
                'course_code': courseCode,
                'course_name': courseName,
                'day_of_week': dayOfWeek,
                'start_time': startTime.isNotEmpty ? startTime : '08:00',
                'end_time': endTime.isNotEmpty ? endTime : '09:00',
                'venue': venue,
                'instructor': instructor,
              });
            }

            slotIndex++;
          }
        }
      }
    } catch (e) {
      print('Error parsing HTML timetable: $e');
    }

    return schedules;
  }
}
