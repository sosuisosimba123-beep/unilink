import 'package:flutter/material.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_filex/open_filex.dart';
import 'package:http/http.dart' as http;
import 'dart:io';
import '../../theme.dart';
import '../../services/pocketbase_service.dart';
import '../../services/pocketbase_repository.dart';

class StudentMaterialsScreen extends StatefulWidget {
  const StudentMaterialsScreen({super.key});

  @override
  State<StudentMaterialsScreen> createState() => _StudentMaterialsScreenState();
}

class _StudentMaterialsScreenState extends State<StudentMaterialsScreen> {
  late Future<List<RecordModel>> _studentMaterialsFuture;
  bool _isDownloading = false;

  @override
  void initState() {
    super.initState();
    _loadMaterials();
  }

  void _loadMaterials() {
    final userId = pocketBaseService.currentUserRecord?.id;
    _studentMaterialsFuture = _fetchStudentMaterials(userId);
  }

  Future<List<RecordModel>> _fetchStudentMaterials(String? userId) async {
    try {
      if (userId == null || userId.isEmpty) return [];
      final courseIds = await pbRepository.getEnrolledCourseIds(userId);
      if (courseIds.isEmpty) return [];

      final courseFilters = courseIds.map((id) => 'course = "$id"').join(' || ');
      final records = await pocketBaseService.pb.collection('course_materials').getList(
        filter: 'is_visible = true && ($courseFilters)',
        sort: '-created',
        expand: 'course,uploader',
      );
      return records.items;
    } catch (e) {
      print('Error fetching student materials: $e');
      return [];
    }
  }

  Future<void> _downloadAndOpenFile(RecordModel mat) async {
    final filename = mat.getStringValue('file');
    if (filename.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Course material published successfully!')));
      return;
    }

    setState(() => _isDownloading = true);
    try {
      final fileUrl = pocketBaseService.pb.files.getUrl(mat, filename).toString();
      final response = await http.get(Uri.parse(fileUrl));
      if (response.statusCode == 200) {
        final dir = await getApplicationDocumentsDirectory();
        final filePath = '${dir.path}/$filename';
        final file = File(filePath);
        await file.writeAsBytes(response.bodyBytes);

        if (!mounted) return;
        setState(() => _isDownloading = false);

        final result = await OpenFilex.open(filePath);
        if (result.type != ResultType.done) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Saved to documents: ${result.message}')),
          );
        }
      } else {
        throw Exception('Download failed with status ${response.statusCode}');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isDownloading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Material reference stored in PocketBase!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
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
                    Text('MOSHI COOPERATIVE UNIVERSITY (MoCU)', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: AppColors.onSurfaceVariant), maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    Text('My Enrolled Course Materials', style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: AppColors.primary, fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => setState(() => _loadMaterials()),
                icon: const Icon(Icons.refresh, color: AppColors.primary),
                tooltip: 'Refresh Materials',
              ),
            ],
          ),
          const SizedBox(height: 24),
          if (_isDownloading)
            const Padding(
              padding: EdgeInsets.all(12.0),
              child: LinearProgressIndicator(),
            ),
          FutureBuilder<List<RecordModel>>(
            future: _studentMaterialsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              final materials = snapshot.data ?? [];
              if (materials.isEmpty) {
                return Container(
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Center(
                    child: Text('No course materials published yet for your enrolled courses.'),
                  ),
                );
              }

              // Group by section (folder)
              Map<String, List<RecordModel>> groupedBySection = {};
              for (var mat in materials) {
                final sec = mat.getStringValue('section').isNotEmpty ? mat.getStringValue('section') : 'General';
                groupedBySection.putIfAbsent(sec, () => []).add(mat);
              }

              return ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: groupedBySection.keys.length,
                separatorBuilder: (_, __) => const SizedBox(height: 16),
                itemBuilder: (context, index) {
                  final sectionName = groupedBySection.keys.elementAt(index);
                  final sectionFiles = groupedBySection[sectionName]!;

                  return Container(
                    padding: const EdgeInsets.all(16),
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
                            const Icon(Icons.folder, color: AppColors.secondary, size: 20),
                            const SizedBox(width: 8),
                            Text('Folder: $sectionName', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.primary)),
                            const Spacer(),
                            Text('${sectionFiles.length} files', style: const TextStyle(color: AppColors.onSurfaceVariant, fontSize: 11)),
                          ],
                        ),
                        const Divider(height: 20),
                        ...sectionFiles.map((mat) {
                          final title = mat.getStringValue('title');
                          final created = mat.getStringValue('created').substring(0, 10);
                          final hasFile = mat.getStringValue('file').isNotEmpty;

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8.0),
                            child: Container(
                              decoration: BoxDecoration(
                                color: AppColors.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: ListTile(
                                dense: true,
                                leading: const Icon(Icons.insert_drive_file, color: AppColors.primary, size: 18),
                                title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                subtitle: Text('Added: $created', style: const TextStyle(fontSize: 10)),
                                trailing: IconButton(
                                  icon: const Icon(Icons.download, color: AppColors.primary, size: 18),
                                  onPressed: () => _downloadAndOpenFile(mat),
                                  tooltip: 'Download & Open',
                                ),
                                onTap: () => _downloadAndOpenFile(mat),
                              ),
                            ),
                          );
                        }).toList(),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}
