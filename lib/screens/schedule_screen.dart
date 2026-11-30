import 'package:flutter/material.dart';
import 'package:pocketbase/pocketbase.dart';
import '../theme.dart';
import '../models/schedule_model.dart';
import '../services/pocketbase_repository.dart';
import '../services/pocketbase_service.dart';
import '../utils/date_helper.dart';

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  late Future<List<ScheduleModel>> _schedulesFuture;

  @override
  void initState() {
    super.initState();
    _loadSchedules();
  }

  void _loadSchedules() {
    final userId = pocketBaseService.currentUserRecord?.id;
    _schedulesFuture = pbRepository.getSchedules(userId: userId);
  }

  @override
  Widget build(BuildContext context) {
    final userGroup = pocketBaseService.currentUserModel?.groupCode ?? 'All Groups';
    final todayDay = DateHelper.getTodayDayOfWeek();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'MOSHI COOPERATIVE UNIVERSITY (MoCU) • TODAY: ${todayDay.toUpperCase()}',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: AppColors.onSurfaceVariant,
                            letterSpacing: 1.1,
                            fontWeight: FontWeight.bold,
                          ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "Today's Timetable",
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: () {
                  setState(() {
                    _loadSchedules();
                  });
                },
                icon: const Icon(Icons.refresh, color: AppColors.primary),
                tooltip: 'Refresh Schedules',
              ),
            ],
          ),
          const SizedBox(height: 24),
          FutureBuilder<List<ScheduleModel>>(
            future: _schedulesFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(child: Text('Error loading schedules: ${snapshot.error}'));
              }
              final schedules = snapshot.data ?? [];
              
              // Filter strictly for today's day of week
              final todaySchedules = schedules.where((s) => s.dayOfWeek.toLowerCase() == todayDay.toLowerCase()).toList();

              if (todaySchedules.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.event_available, size: 48, color: Colors.green),
                        const SizedBox(height: 16),
                        Text('No classes scheduled for today ($todayDay). Enjoy your free time!'),
                        const SizedBox(height: 8),
                        Text('Group: $userGroup', style: const TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12)),
                      ],
                    ),
                  ),
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 2,
                    child: Stack(
                      children: [
                        Positioned(
                          left: 64,
                          top: 0,
                          bottom: 0,
                          width: 2,
                          child: Container(color: AppColors.outlineVariant),
                        ),
                        Column(
                          children: todaySchedules.map((schedule) {
                            final hasEnded = DateHelper.hasClassEnded(schedule.endTime);
                            return _buildScheduleItem(
                              context,
                              schedule.startTime.isNotEmpty ? schedule.startTime : '09:00',
                              'AM',
                              schedule.courseCode.isNotEmpty ? schedule.courseCode : 'SUBJ',
                              schedule.courseName.isNotEmpty ? schedule.courseName : 'Course Name',
                              schedule.venue.isNotEmpty ? schedule.venue : 'Campus',
                              schedule.instructor.isNotEmpty ? schedule.instructor : 'Instructor',
                              hasEnded,
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                  if (MediaQuery.of(context).size.width > 1000)
                    const SizedBox(width: 40),
                  if (MediaQuery.of(context).size.width > 1000)
                    Expanded(
                      flex: 1,
                      child: Column(
                        children: [
                          _buildMiniCalendar(context),
                          const SizedBox(height: 24),
                          _buildExamPeriodCard(context),
                          const SizedBox(height: 24),
                          _buildSupportDeskCard(context),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildScheduleItem(
    BuildContext context,
    String time,
    String ampm,
    String code,
    String title,
    String location,
    String instructor,
    bool hasEnded,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 64,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  time,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: hasEnded ? AppColors.onSurfaceVariant.withOpacity(0.5) : AppColors.onSurfaceVariant,
                        decoration: hasEnded ? TextDecoration.lineThrough : null,
                      ),
                ),
                Text(
                  ampm,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.onSurfaceVariant.withOpacity(0.4),
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 24),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: hasEnded ? AppColors.surfaceContainerLow.withOpacity(0.6) : AppColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: hasEnded ? Colors.grey.shade400 : AppColors.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (hasEnded)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text('COMPLETED (TIME PASSED)', style: TextStyle(color: Colors.grey, fontSize: 9, fontWeight: FontWeight.bold)),
                    ),
                  Row(
                    children: [
                      Container(
                        width: 4,
                        height: 24,
                        decoration: BoxDecoration(
                          color: hasEnded ? Colors.grey : AppColors.primary,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    code,
                                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                          color: hasEnded ? AppColors.onSurfaceVariant.withOpacity(0.5) : AppColors.onSurfaceVariant,
                                          decoration: hasEnded ? TextDecoration.lineThrough : null,
                                        ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                FutureBuilder<List<RecordModel>>(
                                  future: pocketBaseService.pb.collection('users').getList(filter: 'name ~ "$instructor"').then((res) => res.items),
                                  builder: (context, snapshot) {
                                    final users = snapshot.data ?? [];
                                    final isOnCampus = users.isNotEmpty ? users.first.getBoolValue('is_on_campus') : true;
                                    
                                    if (!isOnCampus) {
                                      return Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Colors.orange.shade100,
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Text('⚠️ Lecturer Away', style: TextStyle(color: Colors.orange.shade900, fontSize: 10, fontWeight: FontWeight.bold)),
                                      );
                                    }
                                    return Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.green.shade100,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text('🟢 On Campus', style: TextStyle(color: Colors.green.shade800, fontSize: 10, fontWeight: FontWeight.bold)),
                                    );
                                  },
                                ),
                              ],
                            ),
                            Text(
                              title,
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                    color: hasEnded ? AppColors.onSurfaceVariant.withOpacity(0.6) : AppColors.primary,
                                    decoration: hasEnded ? TextDecoration.lineThrough : null,
                                    decorationColor: Colors.grey,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _buildInfoTag(context, Icons.location_on, location, false),
                      _buildInfoTag(context, Icons.person, instructor, false),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoTag(BuildContext context, IconData icon, String text, bool isInSession) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppColors.onSurfaceVariant),
          const SizedBox(width: 4),
          Text(text, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: AppColors.onSurfaceVariant)),
        ],
      ),
    );
  }

  Widget _buildMiniCalendar(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('MoCU Live Timetable', style: Theme.of(context).textTheme.titleLarge?.copyWith(color: AppColors.primary)),
              const Icon(Icons.calendar_today, color: AppColors.onSurfaceVariant),
            ],
          ),
          const SizedBox(height: 16),
          Text('Schedules sync in real-time with lecturer presence status.', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.onSurfaceVariant)),
        ],
      ),
    );
  }

  Widget _buildExamPeriodCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.assignment, color: AppColors.secondary),
              const SizedBox(width: 12),
              Text('Exam Eligibility', style: Theme.of(context).textTheme.titleLarge?.copyWith(color: AppColors.primary)),
            ],
          ),
          const SizedBox(height: 12),
          Text('Maintain at least 75% attendance across all registered courses to qualify for semester examinations.', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.onSurfaceVariant)),
        ],
      ),
    );
  }

  Widget _buildSupportDeskCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.help_outline, color: AppColors.secondary),
              const SizedBox(width: 12),
              Text('Academic Support', style: Theme.of(context).textTheme.titleLarge?.copyWith(color: AppColors.primary)),
            ],
          ),
          const SizedBox(height: 12),
          Text('Contact your department coordinator or IT support for timetable discrepancies.', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.onSurfaceVariant)),
        ],
      ),
    );
  }
}
