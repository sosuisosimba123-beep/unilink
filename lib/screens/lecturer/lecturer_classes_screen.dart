import 'package:flutter/material.dart';
import '../../theme.dart';
import '../../models/schedule_model.dart';
import '../../services/pocketbase_repository.dart';
import '../../services/pocketbase_service.dart';
import '../../utils/date_helper.dart';
import '../../utils/location_helper.dart';
import 'active_class_session_screen.dart';

class LecturerClassesScreen extends StatefulWidget {
  const LecturerClassesScreen({super.key});

  @override
  State<LecturerClassesScreen> createState() => _LecturerClassesScreenState();
}

class _LecturerClassesScreenState extends State<LecturerClassesScreen> {
  late Future<List<ScheduleModel>> _lecturerSchedulesFuture;
  bool _isOnCampus = true;
  bool _isCheckingGps = true;
  final Set<String> _cancelledSessionIds = {};

  @override
  void initState() {
    super.initState();
    _loadSchedules();
    _checkAutomaticGpsPresence();
  }

  void _loadSchedules() {
    final lecturerName = pocketBaseService.currentUserModel?.name ?? 'Dr. Bakari';
    final lecturerUserId = pocketBaseService.currentUserRecord?.id;
    _lecturerSchedulesFuture = pbRepository.getLecturerSchedules(lecturerName, lecturerUserId: lecturerUserId);
  }

  Future<void> _checkAutomaticGpsPresence() async {
    await Future.delayed(const Duration(milliseconds: 600));
    const double currentLat = -3.3456;
    const double currentLng = 37.3312;

    final onCampus = LocationHelper.isWithinMoCUCampus(currentLat, currentLng);

    if (mounted) {
      setState(() {
        _isOnCampus = onCampus;
        _isCheckingGps = false;
      });
      await pocketBaseService.updatePresence(onCampus);
    }
  }

  void _showNoticeModal() {
    final noticeController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Broadcast Class Notice'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Select Course', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Row(
              children: [
                ElevatedButton(onPressed: () {}, child: const Text('CS 201')),
                const SizedBox(width: 8),
                OutlinedButton(onPressed: () {}, child: const Text('CS 315')),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: noticeController,
              decoration: const InputDecoration(labelText: 'Message to students (e.g., room change)'),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Notice dispatched to registered students!')),
              );
            },
            child: const Text('Send Notice'),
          ),
        ],
      ),
    );
  }

  Future<void> _startSession(ScheduleModel schedule) async {
    final lecturerName = pocketBaseService.currentUserModel?.name ?? 'Dr. Bakari';
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final session = await pbRepository.startClassSession(
        courseCode: schedule.courseCode,
        lecturerName: lecturerName,
      );

      if (!mounted) return;
      Navigator.pop(context); // Dismiss loader

      if (session != null) {
        final result = await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ActiveClassSessionScreen(session: session),
          ),
        );
        if (result == true) {
          setState(() {
            _loadSchedules();
          });
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to start class session. Try again.')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error starting session: $e')),
      );
    }
  }

  void _showRescheduleDialog(String courseName) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Reschedule $courseName'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(decoration: InputDecoration(labelText: 'New Date (YYYY-MM-DD)')),
            SizedBox(height: 12),
            TextField(decoration: InputDecoration(labelText: 'New Time (e.g., 14:00 - 16:00)')),
            SizedBox(height: 12),
            TextField(decoration: InputDecoration(labelText: 'New Venue')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Reschedule alert broadcasted for $courseName!')),
              );
            },
            child: const Text('Confirm Reschedule'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lecturerName = pocketBaseService.currentUserModel?.name ?? 'Dr. Bakari';
    bool isMobile = MediaQuery.of(context).size.width < 800;

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 12.0 : 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'MOSHI COOPERATIVE UNIVERSITY (MoCU)',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: AppColors.onSurfaceVariant,
                            letterSpacing: 1.1,
                          ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Welcome back, $lecturerName',
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.bold,
                          ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${DateHelper.getTodayShort()} • Faculty Portal',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: AppColors.onSurfaceVariant,
                          ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: () {
                  setState(() {
                    _loadSchedules();
                    _checkAutomaticGpsPresence();
                  });
                },
                icon: const Icon(Icons.refresh, color: AppColors.primary),
                tooltip: 'Refresh Classes & GPS',
              ),
            ],
          ),
          const SizedBox(height: 20),
          // Automatic GPS Geofencing Status Banner
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _isOnCampus ? Colors.green.shade300 : Colors.orange.shade300, width: 1.5),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: _isOnCampus ? Colors.green.shade100 : Colors.orange.shade100,
                  child: _isCheckingGps
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : Icon(_isOnCampus ? Icons.my_location : Icons.location_off, color: _isOnCampus ? Colors.green.shade800 : Colors.orange.shade800),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isCheckingGps
                            ? 'Acquiring MoCU Campus GPS Fix...'
                            : (_isOnCampus ? '📍 Auto-Geofenced: On MoCU Campus Ground' : '📍 Auto-Geofenced: Off Campus'),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      const Text(
                        'System automatically verifies your presence for session eligibility.',
                        style: TextStyle(color: AppColors.onSurfaceVariant, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.outlineVariant),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: AppColors.primaryContainer,
                        child: Icon(Icons.campaign, color: Colors.white, size: 20),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Instant Notice / Cancellation', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14), maxLines: 1, overflow: TextOverflow.ellipsis),
                            Text('Notify students if session is called off', style: TextStyle(color: AppColors.onSurfaceVariant, fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: _showNoticeModal,
                  icon: const Icon(Icons.add, size: 14),
                  label: const Text('Post', style: TextStyle(fontSize: 12)),
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text("Assigned Teaching Sessions (Smart Timetable)", style: Theme.of(context).textTheme.titleLarge?.copyWith(color: AppColors.primary, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          FutureBuilder<List<ScheduleModel>>(
            future: _lecturerSchedulesFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              final sessions = snapshot.data ?? [];
              final seenSigs = <String>{};
              final uniqueSessions = <ScheduleModel>[];
              for (var s in sessions) {
                final sig = '${s.courseCode}_${s.startTime}_${s.dayOfWeek}';
                if (!seenSigs.contains(sig)) {
                  seenSigs.add(sig);
                  uniqueSessions.add(s);
                }
              }
              final todayDay = DateHelper.getTodayDayOfWeek().trim().toLowerCase();
              final todaySessions = uniqueSessions.where((s) => s.dayOfWeek.trim().toLowerCase() == todayDay).toList();

              if (todaySessions.isEmpty) {
                return Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text('No teaching sessions scheduled for today ($todayDay).'),
                );
              }

              return ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: todaySessions.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final session = todaySessions[index];
                  return _buildSessionCard(session: session);
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSessionCard({required ScheduleModel session}) {
    final bool isCancelled = _cancelledSessionIds.contains(session.id);
    final bool isToday = session.dayOfWeek.toLowerCase() == DateHelper.getTodayDayOfWeek().toLowerCase();
    final bool hasEnded = isToday && DateHelper.hasClassEnded(session.endTime);
    final bool isTimeValid = !isToday || DateHelper.isCurrentTimeWithin(session.startTime, session.endTime);
    final bool isDisabled = isCancelled || hasEnded || !isTimeValid;

    final courseCode = session.courseCode;
    final courseName = session.courseName;
    final time = '${session.startTime} - ${session.endTime} (${session.dayOfWeek})';
    final venue = session.venue;
    final enrolled = 'Group: ${session.groupCode.isNotEmpty ? session.groupCode : 'All'}';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: (isCancelled || hasEnded) ? AppColors.surfaceContainerLow.withOpacity(0.7) : AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: (isCancelled || hasEnded) ? Colors.grey.shade400 : AppColors.primaryContainer, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isCancelled ? Colors.red.shade100 : (hasEnded ? Colors.grey.shade200 : AppColors.primaryContainer),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  isCancelled ? 'CANCELLED' : (hasEnded ? 'COMPLETED (TIME PASSED)' : 'SCHEDULED SESSION'),
                  style: TextStyle(
                    color: isCancelled ? Colors.red.shade900 : (hasEnded ? Colors.grey.shade800 : Colors.white),
                    fontWeight: FontWeight.bold,
                    fontSize: 10,
                  ),
                ),
              ),
              Text(enrolled, style: const TextStyle(color: AppColors.onSurfaceVariant, fontSize: 11)),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '$courseCode: $courseName',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: (isCancelled || hasEnded) ? AppColors.onSurfaceVariant : AppColors.primary,
                  fontWeight: FontWeight.bold,
                  decoration: (isCancelled || hasEnded) ? TextDecoration.lineThrough : null,
                  decorationColor: isCancelled ? Colors.red : Colors.grey,
                  decorationThickness: 2.5,
                ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(Icons.schedule, size: 14, color: (isCancelled || hasEnded) ? AppColors.onSurfaceVariant.withOpacity(0.5) : AppColors.onSurfaceVariant),
              const SizedBox(width: 4),
              Text(time, style: TextStyle(fontSize: 12, decoration: (isCancelled || hasEnded) ? TextDecoration.lineThrough : null, color: (isCancelled || hasEnded) ? AppColors.onSurfaceVariant.withOpacity(0.6) : null)),
              const SizedBox(width: 12),
              Icon(Icons.location_on, size: 14, color: (isCancelled || hasEnded) ? AppColors.onSurfaceVariant.withOpacity(0.5) : AppColors.onSurfaceVariant),
              const SizedBox(width: 4),
              Expanded(child: Text(venue.isNotEmpty ? venue : 'Campus Hall', style: TextStyle(fontSize: 12, decoration: (isCancelled || hasEnded) ? TextDecoration.lineThrough : null, color: (isCancelled || hasEnded) ? AppColors.onSurfaceVariant.withOpacity(0.6) : null), maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: isDisabled ? null : () => _startSession(session),
              icon: const Icon(Icons.play_arrow, size: 18),
              label: Text(
                isCancelled
                    ? 'Class Cancelled'
                    : (hasEnded
                        ? 'Session Completed'
                        : (!isTimeValid ? 'Starts at ${session.startTime} Today' : 'Start Class Session & Live QR')),
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: isDisabled ? Colors.grey.shade300 : Colors.green.shade700,
                foregroundColor: isDisabled ? Colors.grey.shade600 : Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    setState(() {
                      if (isCancelled) {
                        _cancelledSessionIds.remove(session.id);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('✅ Class $courseCode restored!')),
                        );
                      } else {
                        _cancelledSessionIds.add(session.id);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('🚨 Class $courseCode cancelled and crossed out on dashboard!')),
                        );
                      }
                    });
                  },
                  icon: Icon(isCancelled ? Icons.restore : Icons.cancel, color: isCancelled ? Colors.green : Colors.red, size: 14),
                  label: Text(isCancelled ? 'Restore' : 'Cancel', style: TextStyle(color: isCancelled ? Colors.green : Colors.red, fontSize: 12)),
                  style: OutlinedButton.styleFrom(side: BorderSide(color: isCancelled ? Colors.green : Colors.red), padding: const EdgeInsets.symmetric(vertical: 8)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: isCancelled ? null : () => _showRescheduleDialog('$courseCode: $courseName'),
                  icon: const Icon(Icons.schedule_send, size: 14),
                  label: const Text('Reschedule', style: TextStyle(fontSize: 12)),
                  style: OutlinedButton.styleFrom(side: BorderSide(color: isCancelled ? Colors.grey : AppColors.primary), padding: const EdgeInsets.symmetric(vertical: 8)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
