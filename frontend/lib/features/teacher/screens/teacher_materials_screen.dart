import 'dart:async';
import 'dart:convert';

import 'package:ashadeep/core/enums/education_level.dart';
import 'package:ashadeep/core/network/api_client.dart';
import 'package:ashadeep/core/network/api_timeout_policy.dart';
import 'package:ashadeep/core/services/auth_service.dart';
import 'package:ashadeep/core/widgets/fade_in_list_item.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/features/student/screens/student_book_reader_screen.dart';
import 'package:ashadeep/utils/constants.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;

class TeacherMaterialsScreen extends StatefulWidget {
  final bool? demoModeOverride;
  final bool embedded;
  final int refreshVersion;
  final ApiClient? apiClient;

  const TeacherMaterialsScreen({
    super.key,
    this.demoModeOverride,
    this.embedded = false,
    this.refreshVersion = 0,
    this.apiClient,
  });

  @override
  State<TeacherMaterialsScreen> createState() => _TeacherMaterialsScreenState();
}

class _TeacherMaterialsScreenState extends State<TeacherMaterialsScreen> {
  ApiClient get _apiClient => widget.apiClient ?? ApiClient.instance;

  bool _isLoading = true;
  bool _isUploading = false;
  String? _errorMessage;
  String _storageMode = 'DEMO';
  int _maxUploadMb = 150;
  String _selectedLevelFilter = 'all';

  List<Map<String, dynamic>> _materials = [];
  List<Map<String, dynamic>> _subjects = [
    {'id': 1, 'name': 'Toán'},
    {'id': 2, 'name': 'Tiếng Việt'},
    {'id': 3, 'name': 'Ngữ văn'},
    {'id': 4, 'name': 'Tiếng Anh'},
    {'id': 5, 'name': 'Tự nhiên & Xã hội'},
    {'id': 6, 'name': 'Đạo đức'},
    {'id': 7, 'name': 'Tin học'},
    {'id': 8, 'name': 'KHTN'},
    {'id': 9, 'name': 'Lịch sử & Địa lý'},
    {'id': 10, 'name': 'GDCD'},
    {'id': 11, 'name': 'Vật lý'},
    {'id': 12, 'name': 'Hóa học'},
    {'id': 13, 'name': 'Sinh học'},
    {'id': 14, 'name': 'Lịch sử'},
    {'id': 15, 'name': 'Địa lý'},
  ];
  List<Map<String, dynamic>> _classes = [
    {'id': 1, 'name': 'Lớp 3A', 'educationLevel': 'primary'},
  ];

  static const Map<String, String> _subjectViLabels = {
    'mathematics': 'Toán',
    'math': 'Toán',
    'english': 'Tiếng Anh',
    'science': 'Khoa học',
  };

  static String _localizeSubjectName(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 'Môn học';
    return _subjectViLabels[trimmed.toLowerCase()] ?? trimmed;
  }

  static EducationLevel _toEducationLevelEnum(String level) {
    switch (level) {
      case 'secondary':
        return EducationLevel.secondary;
      case 'high_school':
        return EducationLevel.highSchool;
      default:
        return EducationLevel.primary;
    }
  }

  List<Map<String, dynamic>> _subjectsForLevel(String level) {
    final allowedNames = EducationLevelHelper.getDefaultSubjects(
      _toEducationLevelEnum(level),
    ).where((s) => s != 'Tất cả').toList();
    final byLower = <String, Map<String, dynamic>>{};
    for (final s in _subjects) {
      final name = s['name']?.toString().trim() ?? '';
      if (name.isNotEmpty) {
        byLower[name.toLowerCase()] = s;
      }
    }
    final filtered = <Map<String, dynamic>>[];
    for (final name in allowedNames) {
      final match = byLower[name.toLowerCase()];
      if (match != null) {
        filtered.add(match);
      }
    }
    return filtered.isNotEmpty ? filtered : _subjects;
  }

  static String _inferEducationLevelFromText(String? raw) {
    final digits = RegExp(r'\d+').firstMatch(raw ?? '')?.group(0);
    final grade = digits != null ? int.tryParse(digits) : null;
    if (grade == null || grade <= 5) return 'primary';
    if (grade <= 9) return 'secondary';
    return 'high_school';
  }

  static String _levelLabelVi(String? level) {
    switch (level) {
      case 'primary':
        return 'Tiểu học';
      case 'secondary':
        return 'THCS';
      case 'high_school':
        return 'THPT';
      case 'shared':
        return 'Dùng chung';
      default:
        return '';
    }
  }

  /// Dòng thông tin vị trí lưu trữ (object key GCS hoặc đường dẫn local) + file_id, material_id.
  /// Quy ước khớp `GcsMaterialBlobStore`: materials/raw/{level}/{fileId}/source.pdf
  /// và materials/pages/{level}/{fileId}/p0001.jpg. Trả về null nếu chưa có file_id.
  String? _buildStorageInfo(
    Map<String, dynamic> item,
    Map? firstFile,
    dynamic pageCount,
  ) {
    final fileId = int.tryParse(firstFile?['id']?.toString() ?? '');
    if (fileId == null) return null;
    final materialId = item['id']?.toString() ?? '?';
    final level = firstFile?['educationLevel']?.toString().trim() ?? '';
    final levelPart = level.isNotEmpty ? '$level/' : '';
    final prefix = _storageMode == 'GCS' ? 'materials' : 'uploads/materials';
    final label = _storageMode == 'GCS' ? 'GCS' : 'Local';
    final pages = pageCount != null ? ' ($pageCount trang)' : '';
    return 'material_id: $materialId · file_id: $fileId\n'
        '$label PDF gốc: $prefix/raw/$levelPart$fileId/source.pdf\n'
        '$label ảnh trang: $prefix/pages/$levelPart$fileId/$pages';
  }

  static String? _resolveMaterialLevel(Map<String, dynamic> item) {
    final files = item['files'];
    if (files is List && files.isNotEmpty && files.first is Map) {
      final lvl = (files.first as Map)['educationLevel']?.toString().trim();
      if (lvl != null && lvl.isNotEmpty) return lvl;
    }
    final targets = item['targetClasses'];
    if (targets is List && targets.isNotEmpty && targets.first is Map) {
      final sc = (targets.first as Map)['schoolClass'];
      if (sc is Map) {
        return _inferEducationLevelFromText(
          sc['grade']?.toString() ?? sc['name']?.toString(),
        );
      }
    }
    return null;
  }

  Future<bool> _isEffectiveDemoSession() async {
    if (widget.demoModeOverride != null) {
      return widget.demoModeOverride!;
    }
    return AuthService().isDemoSessionActive();
  }

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void didUpdateWidget(covariant TeacherMaterialsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshVersion != oldWidget.refreshVersion &&
        !_isUploading &&
        !_isLoading) {
      _loadData(forceRefresh: true);
    }
  }

  Future<void> _loadData({bool forceRefresh = false}) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    if (await _isEffectiveDemoSession()) {
      await Future.delayed(const Duration(milliseconds: 150));
      if (!mounted) return;
      setState(() {
        _storageMode = 'DEMO';
        _maxUploadMb = 50;
        _materials = [
          {
            'id': 101,
            'title': 'Sách Toán 3 - Tập 1 (Demo)',
            'description': 'Tài liệu ôn tập chương 1',
            'subject': {'id': 1, 'name': 'Toán'},
            'createdAt': '2026-12-14',
            'files': [
              {
                'id': 1101,
                'educationLevel': 'primary',
                'pageCount': 118,
                'renderStatus': 'READY',
              },
            ],
          },
          {
            'id': 102,
            'title': 'Đề cương Tiếng Việt (Demo)',
            'description': 'Bài đọc tuần 12',
            'subject': {'id': 2, 'name': 'Tiếng Việt'},
            'createdAt': '2026-12-12',
            'files': [
              {
                'id': 1102,
                'educationLevel': 'secondary',
                'pageCount': 40,
                'renderStatus': 'READY',
              },
            ],
          },
        ];
        _isLoading = false;
      });
      return;
    }

    try {
      final res = await _apiClient.get(
        '/teacher/materials',
        policy: ApiTimeoutPolicy.fastRead,
        useCache: !forceRefresh,
      );
      final subjRes = await _apiClient.get(
        '/subjects',
        policy: ApiTimeoutPolicy.fastRead,
        useCache: !forceRefresh,
      );

      String detectedStorageMode = 'LOCAL';
      int detectedMaxUploadMb = 150;
      try {
        final storageRes = await _apiClient.get(
          '/teacher/materials/storage-status',
          policy: ApiTimeoutPolicy.fastRead,
          useCache: !forceRefresh,
        );
        if (storageRes is Map) {
          detectedStorageMode = storageRes['cloudEnabled'] == true
              ? 'GCS'
              : 'LOCAL';
          final parsedMax = int.tryParse(
            storageRes['maxUploadMb']?.toString() ?? '',
          );
          if (parsedMax != null && parsedMax > 0) {
            detectedMaxUploadMb = parsedMax;
          }
        }
      } catch (_) {}

      final classList = <Map<String, dynamic>>[];
      final seenClassIds = <int>{};
      try {
        final authClassesRes = await _apiClient.get(
          '/teacher/materials/classes',
          policy: ApiTimeoutPolicy.fastRead,
          useCache: !forceRefresh,
        );
        if (authClassesRes is List) {
          for (final item in authClassesRes.whereType<Map>()) {
            final id = int.tryParse(item['id']?.toString() ?? '');
            final name = item['name']?.toString().trim() ?? '';
            if (id != null && name.isNotEmpty && seenClassIds.add(id)) {
              final level = item['educationLevel']?.toString().trim();
              classList.add({
                'id': id,
                'name': name,
                'educationLevel': (level != null && level.isNotEmpty)
                    ? level
                    : _inferEducationLevelFromText(
                        item['grade']?.toString() ?? name,
                      ),
              });
            }
          }
        }
      } catch (_) {
        try {
          final assignRaw = await _apiClient.get(
            '/teaching-assignments/me',
            policy: ApiTimeoutPolicy.fastRead,
            useCache: !forceRefresh,
          );
          final assignRes = assignRaw is List
              ? assignRaw.whereType<Map>().toList()
              : const <Map>[];
          for (final item in assignRes) {
            final sc = item['schoolClass'];
            if (sc is Map && sc['id'] != null) {
              final id = int.tryParse(sc['id'].toString());
              if (id != null && seenClassIds.add(id)) {
                final grade = sc['grade']?.toString() ?? '';
                final sec = sc['section']?.toString() ?? '';
                final name = 'Lớp $grade$sec'.trim();
                classList.add({
                  'id': id,
                  'name': name,
                  'educationLevel': _inferEducationLevelFromText(
                    grade.isNotEmpty ? grade : name,
                  ),
                });
              }
            }
          }
        } catch (_) {}
      }

      if (!mounted) return;
      final loadedMaterials = res is List
          ? res
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList()
          : <Map<String, dynamic>>[];

      final subjectsByDisplay = <String, Map<String, dynamic>>{};
      if (subjRes is List) {
        for (final e in subjRes.whereType<Map>()) {
          final rawName = e['name']?.toString().trim() ?? 'Môn học';
          final displayName = _localizeSubjectName(rawName);
          final key = displayName.toLowerCase();
          final isExactVietnamese = rawName.toLowerCase() == key;
          final existing = subjectsByDisplay[key];
          if (existing == null ||
              (isExactVietnamese && existing['_isExactVi'] != true)) {
            subjectsByDisplay[key] = {
              'id': e['id'],
              'name': displayName,
              '_isExactVi': isExactVietnamese,
            };
          }
        }
      }
      final loadedSubjects = subjectsByDisplay.values
          .map((e) => {'id': e['id'], 'name': e['name']})
          .toList();

      setState(() {
        _storageMode = detectedStorageMode;
        _maxUploadMb = detectedMaxUploadMb;
        _materials = loadedMaterials;
        if (loadedSubjects.isNotEmpty) _subjects = loadedSubjects;
        _classes = classList;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      final errText = e.toString();
      final isUnauthorized =
          errText.contains('401') || errText.contains('UnauthorizedException');
      if (forceRefresh && !isUnauthorized && _materials.isNotEmpty) {
        setState(() {
          _errorMessage = null;
          _isLoading = false;
        });
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: const Text(
              'Không thể làm mới danh sách tài liệu. Đang hiển thị dữ liệu cũ.',
              style: TextStyle(color: Colors.white),
            ),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
      setState(() {
        _errorMessage = isUnauthorized
            ? 'Phiên đăng nhập đã hết hạn hoặc không hợp lệ (401). Vui lòng đăng nhập lại bằng tài khoản Giáo viên thật.'
            : 'Không thể tải danh sách tài liệu: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _openUploadDialog() async {
    final titleController = TextEditingController();
    final descController = TextEditingController();
    const availableLevels = <String>['primary', 'secondary', 'high_school'];
    String selectedLevel = _classes.isNotEmpty
        ? (_classes.first['educationLevel']?.toString() ?? 'primary')
        : 'primary';
    if (!availableLevels.contains(selectedLevel)) {
      selectedLevel = 'primary';
    }
    final initialSubjects = _subjectsForLevel(selectedLevel);
    int? selectedSubjectId = initialSubjects.isNotEmpty
        ? int.tryParse(initialSubjects.first['id'].toString())
        : null;
    final initialFilteredClasses = _classes
        .where(
          (c) =>
              (c['educationLevel']?.toString() ?? 'primary') == selectedLevel,
        )
        .toList();
    int? selectedClassId = initialFilteredClasses.isNotEmpty
        ? int.tryParse(initialFilteredClasses.first['id'].toString())
        : null;
    PlatformFile? pickedPdf;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final levelSubjects = _subjectsForLevel(selectedLevel);
          final validSubjectIds = levelSubjects
              .map((s) => int.tryParse(s['id'].toString()))
              .whereType<int>()
              .toList();
          final currentSubjectId = validSubjectIds.contains(selectedSubjectId)
              ? selectedSubjectId
              : (validSubjectIds.isNotEmpty ? validSubjectIds.first : null);
          final filteredClasses = _classes
              .where(
                (c) =>
                    (c['educationLevel']?.toString() ?? 'primary') ==
                    selectedLevel,
              )
              .toList();
          final targetFolderPreview = _storageMode == 'GCS'
              ? 'materials/raw/$selectedLevel/...'
              : 'uploads/materials/raw/$selectedLevel/...';
          return AlertDialog(
            title: const Text('Tải lên tài liệu PDF'),
            content: SingleChildScrollView(
              child: SizedBox(
                width: 420,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: titleController,
                      decoration: const InputDecoration(
                        labelText: 'Tiêu đề tài liệu',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: descController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Mô tả ngắn (không bắt buộc)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      key: ValueKey('upload_subject_dropdown_$selectedLevel'),
                      initialValue: currentSubjectId,
                      decoration: const InputDecoration(
                        labelText: 'Môn học',
                        border: OutlineInputBorder(),
                      ),
                      items: levelSubjects
                          .map(
                            (s) => DropdownMenuItem<int>(
                              value: int.tryParse(s['id'].toString()),
                              child: Text(s['name']?.toString() ?? ''),
                            ),
                          )
                          .toList(),
                      onChanged: (v) =>
                          setDialogState(() => selectedSubjectId = v),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      key: const ValueKey('upload_education_level_dropdown'),
                      initialValue: selectedLevel,
                      decoration: const InputDecoration(
                        labelText: 'Cấp học',
                        border: OutlineInputBorder(),
                      ),
                      items: availableLevels
                          .map(
                            (lvl) => DropdownMenuItem<String>(
                              value: lvl,
                              child: Text('${_levelLabelVi(lvl)} ($lvl)'),
                            ),
                          )
                          .toList(),
                      onChanged: (lvl) {
                        if (lvl == null) return;
                        setDialogState(() {
                          selectedLevel = lvl;
                          final nextSubjects = _subjectsForLevel(lvl);
                          final nextSubjectIds = nextSubjects
                              .map((s) => int.tryParse(s['id'].toString()))
                              .whereType<int>()
                              .toList();
                          if (!nextSubjectIds.contains(selectedSubjectId)) {
                            selectedSubjectId = nextSubjectIds.isNotEmpty
                                ? nextSubjectIds.first
                                : null;
                          }
                          final nextClasses = _classes
                              .where(
                                (c) =>
                                    (c['educationLevel']?.toString() ??
                                        'primary') ==
                                    lvl,
                              )
                              .toList();
                          selectedClassId = nextClasses.isNotEmpty
                              ? int.tryParse(nextClasses.first['id'].toString())
                              : null;
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    if (filteredClasses.isNotEmpty)
                      DropdownButtonFormField<int>(
                        key: ValueKey('upload_class_dropdown_$selectedLevel'),
                        initialValue: selectedClassId,
                        decoration: const InputDecoration(
                          labelText: 'Lớp áp dụng',
                          border: OutlineInputBorder(),
                        ),
                        items: filteredClasses
                            .map(
                              (c) => DropdownMenuItem<int>(
                                value: int.tryParse(c['id'].toString()),
                                child: Text(c['name']?.toString() ?? ''),
                              ),
                            )
                            .toList(),
                        onChanged: (v) =>
                            setDialogState(() => selectedClassId = v),
                      )
                    else
                      Container(
                        key: const ValueKey('upload_no_class_warning'),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFFCA5A5)),
                        ),
                        child: Text(
                          'Bạn chưa được phân công lớp ở cấp ${_levelLabelVi(selectedLevel)} ($selectedLevel) — không thể tải lên vì học sinh sẽ không nhìn thấy tài liệu.',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF991B1B),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      'Thư mục lưu trữ: $targetFolderPreview',
                      key: const ValueKey('upload_target_folder_preview'),
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final result = await FilePicker.platform.pickFiles(
                          type: FileType.custom,
                          allowedExtensions: ['pdf'],
                          withData: true,
                        );
                        if (result != null && result.files.isNotEmpty) {
                          setDialogState(() => pickedPdf = result.files.single);
                        }
                      },
                      icon: const Icon(Icons.picture_as_pdf_outlined),
                      label: Text(
                        pickedPdf != null
                            ? pickedPdf!.name
                            : 'Chọn tệp PDF (tối đa ${_maxUploadMb}MB)',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Hủy'),
              ),
              ElevatedButton(
                key: const ValueKey('upload_submit_btn'),
                onPressed: filteredClasses.isEmpty
                    ? null
                    : () async {
                        final title = titleController.text.trim();
                        if (title.isEmpty ||
                            currentSubjectId == null ||
                            selectedClassId == null ||
                            pickedPdf == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Vui lòng nhập tiêu đề, chọn môn, lớp áp dụng và tệp PDF.',
                              ),
                              backgroundColor: AppColors.error,
                            ),
                          );
                          return;
                        }
                        Navigator.of(ctx).pop();
                        await _uploadPdf(
                          title: title,
                          description: descController.text.trim(),
                          subjectId: currentSubjectId,
                          classId: selectedClassId,
                          educationLevel: selectedLevel,
                          pickedPdf: pickedPdf!,
                        );
                      },
                child: const Text('Tải lên'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _uploadPdf({
    required String title,
    required String description,
    required int subjectId,
    required int? classId,
    required String educationLevel,
    required PlatformFile pickedPdf,
  }) async {
    setState(() => _isUploading = true);
    try {
      if (await _isEffectiveDemoSession()) {
        await Future.delayed(const Duration(milliseconds: 250));
        if (!mounted) return;
        setState(() {
          _materials.insert(0, {
            'id': DateTime.now().millisecondsSinceEpoch,
            'title': title,
            'description': description,
            'subject': {'id': subjectId, 'name': 'Môn học'},
            'createdAt': 'Hôm nay (Demo)',
          });
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Đã tải lên tài liệu PDF (Demo)!'),
            backgroundColor: AppColors.success,
          ),
        );
        return;
      }

      final token = await AuthService().getToken();
      if (token == null || token.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Chưa có phiên đăng nhập hợp lệ (401). Vui lòng đăng nhập lại bằng tài khoản Giáo viên thật.',
            ),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      }
      final effectiveMaxMb = _storageMode == 'GCS'
          ? _maxUploadMb
          : (kIsWeb && _maxUploadMb > 100 ? 100 : _maxUploadMb);
      final maxBytes = effectiveMaxMb * 1024 * 1024;
      if (pickedPdf.size > maxBytes) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Tệp PDF vượt quá giới hạn ${effectiveMaxMb}MB. Vui lòng nén tệp trước khi tải lên.',
            ),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      }

      if (_storageMode == 'GCS') {
        await _uploadPdfDirectToGcs(
          title: title,
          description: description,
          subjectId: subjectId,
          classId: classId,
          educationLevel: educationLevel,
          pickedPdf: pickedPdf,
        );
        return;
      }

      final uri = Uri.parse('${ApiConstants.baseUrl}/teacher/materials/upload');
      final request = http.MultipartRequest('POST', uri);
      request.headers['Authorization'] = 'Bearer $token';
      request.fields['title'] = title;
      if (description.isNotEmpty) {
        request.fields['description'] = description;
      }
      request.fields['subjectId'] = subjectId.toString();
      if (classId != null) {
        request.fields['classIds'] = classId.toString();
      }
      request.fields['educationLevel'] = educationLevel;

      final bytes = pickedPdf.bytes;
      final filePath = kIsWeb ? null : pickedPdf.path;
      if (bytes != null) {
        request.files.add(
          http.MultipartFile.fromBytes('file', bytes, filename: pickedPdf.name),
        );
      } else if (filePath != null) {
        request.files.add(await http.MultipartFile.fromPath('file', filePath));
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Không đọc được dữ liệu tệp PDF đã chọn. Vui lòng chọn lại.',
            ),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      }

      final streamed = await request.send().timeout(
        const Duration(seconds: 300),
      );
      final response = await http.Response.fromStream(streamed);
      if (!mounted) return;

      if (response.statusCode >= 200 && response.statusCode < 300) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Đã tải lên PDF vào lưu trữ cục bộ và khởi chạy tách trang!',
            ),
            backgroundColor: AppColors.success,
          ),
        );
        await _loadData();
      } else if (response.statusCode == 401) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Phiên đăng nhập đã hết hạn hoặc không hợp lệ (401). Vui lòng đăng nhập lại bằng tài khoản Giáo viên thật.',
            ),
            backgroundColor: AppColors.error,
          ),
        );
      } else if (response.statusCode == 413) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Tệp PDF vượt quá giới hạn dung lượng truyền tải của máy chủ/Cloudflare (tối đa 100MB). Vui lòng nén tệp nhỏ hơn.',
            ),
            backgroundColor: AppColors.error,
          ),
        );
      } else if (response.statusCode == 502 ||
          response.statusCode == 504 ||
          response.statusCode == 524) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Lỗi kết nối máy chủ lưu trữ hoặc quá thời gian phản hồi (${response.statusCode}). Vui lòng kiểm tra Backend/GCS và thử lại.',
            ),
            backgroundColor: AppColors.error,
          ),
        );
      } else {
        String detail = response.body;
        try {
          final parsed = jsonDecode(response.body);
          if (parsed is Map && parsed['message'] != null) {
            detail = parsed['message'].toString();
          }
        } catch (_) {}
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Lỗi tải lên (${response.statusCode}): $detail'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } on TimeoutException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Quá thời gian tải lên. Vui lòng kiểm tra kết nối mạng hoặc thử tệp nhỏ hơn.',
          ),
          backgroundColor: AppColors.error,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Không thể tải lên tài liệu: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isUploading = false);
      }
    }
  }

  Future<void> _uploadPdfDirectToGcs({
    required String title,
    required String description,
    required int subjectId,
    required int? classId,
    required String educationLevel,
    required PlatformFile pickedPdf,
  }) async {
    final bytes = pickedPdf.bytes;
    if (bytes == null || bytes.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Không đọc được dữ liệu tệp PDF đã chọn. Vui lòng chọn lại.',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    int? createdMaterialId;
    try {
      // Bước 1: Xin V4 Signed PUT URL từ Backend (chỉ gửi metadata JSON nhỏ)
      final initRes = await _apiClient.post(
        '/teacher/materials/upload/init',
        body: {
          'title': title,
          if (description.isNotEmpty) 'description': description,
          'subjectId': subjectId,
          if (classId != null) 'classIds': [classId],
          'educationLevel': educationLevel,
          'fileName': pickedPdf.name,
          'fileSize': pickedPdf.size,
        },
        policy: ApiTimeoutPolicy.mutation,
      );

      if (initRes is! Map || initRes['uploadUrl'] == null) {
        throw Exception('Backend không trả về liên kết tải lên GCS hợp lệ.');
      }

      createdMaterialId = int.tryParse(initRes['materialId']?.toString() ?? '');
      final uploadUrl = initRes['uploadUrl'].toString();
      final headers = <String, String>{'Content-Type': 'application/pdf'};
      final reqHeaders = initRes['requiredHeaders'];
      if (reqHeaders is Map) {
        reqHeaders.forEach((k, v) {
          if (k != null && v != null) {
            headers[k.toString()] = v.toString();
          }
        });
      }

      // Bước 2: Đẩy thẳng tệp PDF lên Google Cloud Storage (không gửi Authorization)
      http.Response putRes;
      try {
        putRes = await http
            .put(Uri.parse(uploadUrl), headers: headers, body: bytes)
            .timeout(const Duration(seconds: 300));
      } catch (putErr) {
        if (createdMaterialId != null) {
          try {
            await _apiClient.delete(
              '/teacher/materials/$createdMaterialId',
              policy: ApiTimeoutPolicy.mutation,
            );
          } catch (_) {}
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              kIsWeb
                  ? 'Không thể đẩy tệp trực tiếp lên Google Cloud Storage (có thể bucket chưa bật CORS cho method PUT). Chi tiết: $putErr'
                  : 'Không thể đẩy tệp trực tiếp lên Google Cloud Storage: $putErr',
            ),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      }

      if (putRes.statusCode < 200 || putRes.statusCode >= 300) {
        if (createdMaterialId != null) {
          try {
            await _apiClient.delete(
              '/teacher/materials/$createdMaterialId',
              policy: ApiTimeoutPolicy.mutation,
            );
          } catch (_) {}
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Google Cloud Storage từ chối tải tệp (${putRes.statusCode}). Vui lòng thử lại.',
            ),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      }

      // Bước 3: Báo Backend xác nhận tệp %PDF- và khởi chạy tách trang nền
      await _apiClient.post(
        '/teacher/materials/$createdMaterialId/upload/confirm',
        body: const {},
        policy: ApiTimeoutPolicy.mutation,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Đã tải lên PDF trực tiếp lên Google Cloud Storage và khởi chạy tách trang!',
          ),
          backgroundColor: AppColors.success,
        ),
      );
      await _loadData();
    } catch (e) {
      if (createdMaterialId != null) {
        try {
          await _apiClient.delete(
            '/teacher/materials/$createdMaterialId',
            policy: ApiTimeoutPolicy.mutation,
          );
        } catch (_) {}
      }
      rethrow;
    }
  }

  Future<void> _confirmAndDelete(Map<String, dynamic> material) async {
    final id = int.tryParse(material['id']?.toString() ?? '');
    if (id == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa tài liệu'),
        content: Text(
          'Bạn chắc chắn muốn xóa "${material['title']}"? Toàn bộ file PDF và ảnh trang trên lưu trữ sẽ bị xóa.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Xóa', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    if (await _isEffectiveDemoSession()) {
      if (!mounted) return;
      setState(() {
        _materials.removeWhere((m) => m['id'] == material['id']);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã xóa tài liệu (Demo).'),
          backgroundColor: AppColors.success,
        ),
      );
      return;
    }

    try {
      await _apiClient.delete(
        '/teacher/materials/$id',
        policy: ApiTimeoutPolicy.mutation,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã xóa tài liệu và dọn sạch tệp trên GCS.'),
          backgroundColor: AppColors.success,
        ),
      );
      await _loadData();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Không thể xóa tài liệu: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Map<String, dynamic> _toReaderBookData(Map<String, dynamic> item) {
    final files = item['files'];
    Map<String, dynamic>? firstFile;
    if (files is List && files.isNotEmpty && files.first is Map) {
      firstFile = Map<String, dynamic>.from(files.first as Map);
    }
    final subj = item['subject'];
    final subjectName = subj is Map
        ? (subj['name']?.toString() ?? 'Môn học')
        : (item['subjectName']?.toString() ?? 'Môn học');

    final rawFileId = item['fileId'] ?? firstFile?['id'];
    final resolvedFileId = rawFileId is int
        ? rawFileId
        : int.tryParse(rawFileId?.toString() ?? '');
    final rawPageCount = item['pageCount'] ?? firstFile?['pageCount'];
    final resolvedPageCount = rawPageCount is int
        ? rawPageCount
        : int.tryParse(rawPageCount?.toString() ?? '');

    return {
      ...item,
      'subjectName': subjectName,
      'fileId': ?resolvedFileId,
      'pageCount': ?resolvedPageCount,
    };
  }

  void _openMaterialReader(Map<String, dynamic> item) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => StudentBookReaderScreen(data: _toReaderBookData(item)),
      ),
    );
  }

  Widget _buildMaterialListBody({bool isEmbedded = false}) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_errorMessage!, textAlign: TextAlign.center),
        ),
      );
    }
    if (_materials.isEmpty) {
      return const Center(
        child: Text('Chưa có tài liệu PDF nào được tải lên.'),
      );
    }

    final visibleMaterials = _selectedLevelFilter == 'all'
        ? _materials
        : _materials
              .where((m) => _resolveMaterialLevel(m) == _selectedLevelFilter)
              .toList();

    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
        16,
        isEmbedded ? 8 : 16,
        16,
        isEmbedded ? 24 : 88,
      ),
      itemCount: visibleMaterials.isEmpty ? 2 : visibleMaterials.length + 1,
      itemBuilder: (context, rawIndex) {
        if (rawIndex == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final entry in const [
                  ('all', 'Tất cả'),
                  ('primary', 'Tiểu học'),
                  ('secondary', 'THCS'),
                  ('high_school', 'THPT'),
                ])
                  ChoiceChip(
                    key: ValueKey('teacher_level_filter_${entry.$1}'),
                    label: Text(entry.$2, style: const TextStyle(fontSize: 12)),
                    selected: _selectedLevelFilter == entry.$1,
                    onSelected: (_) =>
                        setState(() => _selectedLevelFilter = entry.$1),
                  ),
              ],
            ),
          );
        }
        if (visibleMaterials.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: Text('Không có tài liệu PDF nào thuộc cấp học này.'),
            ),
          );
        }
        final index = rawIndex - 1;
        final item = visibleMaterials[index];
        final subj = item['subject'];
        final subjName = subj is Map
            ? (subj['name']?.toString() ?? 'Môn học')
            : 'Môn học';
        final itemLevel = _resolveMaterialLevel(item);
        final levelBadge = _levelLabelVi(itemLevel);
        final files = item['files'];
        final firstFile =
            files is List && files.isNotEmpty && files.first is Map
            ? files.first as Map
            : null;
        final pageCount = firstFile?['pageCount'] ?? item['pageCount'];
        final renderStatus = firstFile?['renderStatus']
            ?.toString()
            .toUpperCase();
        final isRendered =
            renderStatus == 'READY' ||
            (renderStatus == null && firstFile?['renderedAt'] != null);
        final statusSuffix = firstFile != null
            ? (renderStatus == 'FAILED'
                  ? ' | Lỗi tách trang${firstFile['errorMessage'] != null ? ': ${firstFile['errorMessage']}' : ''}'
                  : (isRendered
                        ? ' | ${pageCount ?? '?'} trang · Sẵn sàng'
                        : ' | ${pageCount != null ? '$pageCount trang · ' : ''}Đang tách trang...'))
            : '';
        final primary = AppColors.primaryOf(context);
        final storageInfo = _buildStorageInfo(item, firstFile, pageCount);
        return FadeInListItem(
          index: (index + 1).clamp(1, 6),
          duration: const Duration(milliseconds: 400),
          offset: 24.0,
          child: Card(
            margin: const EdgeInsets.only(bottom: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            child: ListTile(
              key: ValueKey('material_tile_${item['id']}'),
              onTap: () => _openMaterialReader(item),
              leading: CircleAvatar(
                backgroundColor: primary.withValues(alpha: 0.12),
                child: Icon(Icons.picture_as_pdf, color: primary),
              ),
              title: Text(
                item['title']?.toString() ?? 'Tài liệu',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$subjName${levelBadge.isNotEmpty ? ' · $levelBadge' : ''}${item['description'] != null && item['description'].toString().isNotEmpty ? ' | ${item['description']}' : ''}$statusSuffix',
                  ),
                  if (storageInfo != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: SelectableText(
                        storageInfo,
                        key: ValueKey('material_storage_info_${item['id']}'),
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          height: 1.35,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    key: ValueKey('open_material_${item['id']}'),
                    icon: Icon(Icons.menu_book_outlined, color: primary),
                    tooltip: 'Đọc sách PDF',
                    onPressed: () => _openMaterialReader(item),
                  ),
                  IconButton(
                    key: ValueKey('delete_material_${item['id']}'),
                    icon: const Icon(
                      Icons.delete_outline,
                      color: AppColors.error,
                    ),
                    tooltip: 'Xóa tài liệu',
                    onPressed: () => _confirmAndDelete(item),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.embedded) {
      final primary = AppColors.primaryOf(context);
      return Material(
        color: Colors.transparent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FadeInListItem(
              index: 0,
              duration: const Duration(milliseconds: 400),
              offset: 24.0,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Kho sách giáo khoa & tài liệu PDF (${_materials.length})',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.refresh),
                      tooltip: 'Làm mới danh sách',
                      onPressed: _isLoading ? null : _loadData,
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      key: const ValueKey('teacher_upload_pdf_btn'),
                      style: FilledButton.styleFrom(backgroundColor: primary),
                      onPressed: _isUploading ? null : _openUploadDialog,
                      icon: _isUploading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.upload_file, size: 18),
                      label: Text(_isUploading ? 'Đang tải...' : 'Tải lên PDF'),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(child: _buildMaterialListBody(isEmbedded: true)),
          ],
        ),
      );
    }

    return ResponsiveWebFrame.wrap(
      context,
      LayoutBuilder(
        builder: (context, constraints) {
          final isUltraNarrow = constraints.maxWidth < 160;
          return Scaffold(
            backgroundColor: AppColors.backgroundOf(context),
            appBar: AppBar(
              automaticallyImplyLeading: !isUltraNarrow,
              title: isUltraNarrow
                  ? null
                  : const Text(
                      'Tài liệu & Sách PDF',
                      overflow: TextOverflow.ellipsis,
                    ),
              actions: isUltraNarrow
                  ? const []
                  : [
                      IconButton(
                        icon: const Icon(Icons.refresh),
                        onPressed: _isLoading ? null : _loadData,
                      ),
                    ],
            ),
            floatingActionButton: FloatingActionButton.extended(
              key: const ValueKey('teacher_upload_pdf_fab'),
              onPressed: _isUploading ? null : _openUploadDialog,
              icon: _isUploading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.upload_file),
              label: Text(_isUploading ? 'Đang tải...' : 'Tải lên PDF'),
            ),
            body: _buildMaterialListBody(),
          );
        },
      ),
    );
  }
}
