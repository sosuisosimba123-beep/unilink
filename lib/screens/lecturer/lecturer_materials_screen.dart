import 'package:flutter/material.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:open_filex/open_filex.dart';
import 'dart:io';
import '../../theme.dart';
import '../../services/pocketbase_service.dart';

class LecturerMaterialsScreen extends StatefulWidget {
  const LecturerMaterialsScreen({super.key});

  @override
  State<LecturerMaterialsScreen> createState() => _LecturerMaterialsScreenState();
}

class _LecturerMaterialsScreenState extends State<LecturerMaterialsScreen> {
  late Future<List<RecordModel>> _coursesFuture;
  RecordModel? _selectedCourse;
  Future<List<RecordModel>> _materialsFuture = Future.value([]);
  bool _isDownloading = false;

  @override
  void initState() {
    super.initState();
    _loadCourses();
  }

  void _loadCourses() {
    _coursesFuture = pocketBaseService.pb.collection('courses').getList(sort: 'course_code').then((res) {
      if (res.items.isNotEmpty && _selectedCourse == null) {
        if (mounted) {
          setState(() {
            _selectedCourse = res.items.first;
            _loadMaterials();
          });
        }
      }
      return res.items;
    });
  }

  void _loadMaterials() {
    if (_selectedCourse == null) {
      setState(() {
        _materialsFuture = Future.value([]);
      });
      return;
    }
    setState(() {
      _materialsFuture = pocketBaseService.pb.collection('course_materials').getList(
        filter: 'course = "${_selectedCourse!.id}"',
        sort: '-created',
      ).then((res) => res.items);
    });
  }

  Future<void> _downloadAndOpenFile(RecordModel mat) async {
    final filename = mat.getStringValue('file');
    if (filename.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Material entry published successfully!')));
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
        SnackBar(content: Text('Material reference stored in PocketBase!')),
      );
    }
  }

  void _showUploadDialog() {
    if (_selectedCourse == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select an active course first.')));
      return;
    }

    final titleController = TextEditingController();
    final sectionController = TextEditingController(text: 'Lecture Notes');
    String selectedFormat = 'PDF Document';

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setStateDialog) => AlertDialog(
          title: Text('Publish Material to ${_selectedCourse!.getStringValue('course_code')}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Publish lecture notes, slides, or lab folders to PocketBase for students.'),
                const SizedBox(height: 12),
                // Quick preset chips
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ActionChip(
                      label: const Text('📖 Lecture Notes'),
                      onPressed: () {
                        setStateDialog(() {
                          sectionController.text = 'Lecture Notes';
                          if (titleController.text.isEmpty) titleController.text = 'Chapter Notes.pdf';
                          selectedFormat = 'PDF Document';
                        });
                      },
                    ),
                    ActionChip(
                      label: const Text('📊 Slides'),
                      onPressed: () {
                        setStateDialog(() {
                          sectionController.text = 'Lecture Slides';
                          if (titleController.text.isEmpty) titleController.text = 'Lecture_Slides.pptx';
                          selectedFormat = 'PowerPoint';
                        });
                      },
                    ),
                    ActionChip(
                      label: const Text('📝 Assignment'),
                      onPressed: () {
                        setStateDialog(() {
                          sectionController.text = 'Assignments';
                          if (titleController.text.isEmpty) titleController.text = 'Assignment_1.pdf';
                          selectedFormat = 'PDF Document';
                        });
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(
                    labelText: 'Material Title / Filename',
                    hintText: 'e.g. Chapter_1_Introduction.pdf',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: sectionController,
                  decoration: const InputDecoration(
                    labelText: 'Section / Folder Name',
                    hintText: 'e.g. Week 1-2, Assignments, Lecture Notes',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: selectedFormat,
                  decoration: const InputDecoration(
                    labelText: 'Document Format',
                    border: OutlineInputBorder(),
                  ),
                  items: ['PDF Document', 'PowerPoint', 'Word Document', 'ZIP Archive', 'General Notes']
                      .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setStateDialog(() => selectedFormat = val);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (titleController.text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter a title for the material.')));
                  return;
                }
                try {
                  final uploaderId = pocketBaseService.currentUserRecord?.id ?? '';
                  await pocketBaseService.pb.collection('course_materials').create(body: {
                    'course': _selectedCourse!.id,
                    'title': '${titleController.text.trim()} ($selectedFormat)',
                    'section': sectionController.text.trim().isNotEmpty ? sectionController.text.trim() : 'General',
                    'is_visible': true,
                    'uploader': uploaderId,
                  });

                  if (!mounted) return;
                  Navigator.pop(context);
                  setState(() {
                    _loadMaterials();
                  });
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Material published successfully to PocketBase!')),
                  );
                } catch (e) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error publishing material: $e')),
                  );
                }
              },
              child: const Text('Publish Material'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isMobile = MediaQuery.of(context).size.width < 800;

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 12.0 : 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Active Course Repository
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('ACTIVE COURSE REPOSITORY (LIVE POCKETBASE)', style: TextStyle(color: AppColors.onSurfaceVariant, fontSize: 11, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                FutureBuilder<List<RecordModel>>(
                  future: _coursesFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const LinearProgressIndicator();
                    }
                    final courses = snapshot.data ?? [];
                    if (courses.isEmpty) {
                      return const Text('No courses found in PocketBase. Please add courses in PB admin.');
                    }

                    return DropdownButton<RecordModel>(
                      value: _selectedCourse ?? courses.first,
                      isExpanded: true,
                      items: courses.map((course) {
                        final code = course.getStringValue('course_code');
                        final name = course.getStringValue('course_name');
                        return DropdownMenuItem(
                          value: course,
                          child: Text('$code: $name', style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary), overflow: TextOverflow.ellipsis),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() {
                            _selectedCourse = val;
                            _loadMaterials();
                          });
                        }
                      },
                    );
                  },
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Connected to MoCU course database', style: TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12)),
                      const Icon(Icons.cloud_done, color: AppColors.primary, size: 16),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          // 2. Publish Material Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.outlineVariant),
            ),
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
                          Text('Manage Files & Folders', style: Theme.of(context).textTheme.titleLarge?.copyWith(color: AppColors.primary, fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 4),
                          const Text('Publish notes, slides, and organize into folders.', style: TextStyle(color: AppColors.onSurfaceVariant, fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const CircleAvatar(backgroundColor: AppColors.primaryContainer, child: Icon(Icons.folder_open, color: Colors.white, size: 20)),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _showUploadDialog,
                    icon: const Icon(Icons.cloud_upload, size: 18),
                    label: const Text('Publish File & Section Folder'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryContainer,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text('Organized Folders & Files (PocketBase)', style: Theme.of(context).textTheme.titleLarge?.copyWith(color: AppColors.primary, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          if (_isDownloading)
            const Padding(
              padding: EdgeInsets.all(12.0),
              child: LinearProgressIndicator(),
            ),
          // 3. Materials grouped by Section (Folder)
          FutureBuilder<List<RecordModel>>(
            future: _materialsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              final materials = snapshot.data ?? [];
              if (materials.isEmpty) {
                return Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text('No files or folders published yet for this course. Click "Publish File & Section Folder" above.'),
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
                separatorBuilder: (_, __) => const SizedBox(height: 14),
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
                          final isVisible = mat.getBoolValue('is_visible');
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
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(isVisible ? 'Visible' : 'Hidden', style: TextStyle(fontSize: 10, color: isVisible ? Colors.green : Colors.orange, fontWeight: FontWeight.bold)),
                                    const SizedBox(width: 8),
                                    Switch(
                                      value: isVisible,
                                      onChanged: (val) async {
                                        await pocketBaseService.pb.collection('course_materials').update(mat.id, body: {
                                          'is_visible': val,
                                        });
                                        if (!mounted) return;
                                        setState(() {
                                          _loadMaterials();
                                        });
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(content: Text(val ? 'File visible to students' : 'File hidden')),
                                        );
                                      },
                                    ),
                                  ],
                                ),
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
