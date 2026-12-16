import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/enums/education_level.dart';
import 'package:ashadeep/core/services/marks_service.dart';
import 'package:ashadeep/core/services/student_service.dart';
import 'package:ashadeep/core/services/teacher_portal_service.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/widgets/app_empty_card.dart';
import 'package:ashadeep/features/teacher/widgets/teacher_identity_card.dart';
import 'package:ashadeep/core/models/school_class.dart';
import 'package:ashadeep/core/models/student.dart';

/// Màn hình Sổ điểm điện tử & Nhập điểm học sinh chuẩn Thông tư 22/27 của Bộ GD&ĐT
class UploadMarksScreen extends StatefulWidget {
  final String teacherId;
  final String teacherName;
  final String initialClass;
  final String initialSubject;

  const UploadMarksScreen({
    super.key,
    this.teacherId = 'GV-DEMO-01',
    this.teacherName = 'Lê Thu Hà',
    this.initialClass = '3-A',
    this.initialSubject = 'Toán',
  });

  @override
  State<UploadMarksScreen> createState() => _UploadMarksScreenState();
}

class _UploadMarksScreenState extends State<UploadMarksScreen> {
  final _marksService = MarksService();
  final _portalService = TeacherPortalService();
  final _studentService = StudentService();

  bool _isLoading = true;
  bool _isSaving = false;

  String _selectedClass = '3-A';
  String _selectedSubject = 'Toán';
  int _selectedSemester = 1; // 1: Học kỳ I, 2: Học kỳ II
  String _activeAssessmentFilter = 'ALL'; // ALL, TX1, TX2, TX3, TX4, GK, CK

  List<SchoolClass> _availableClasses = [];
  List<String> _availableSubjects = ['Toán', 'Tiếng Việt', 'Đạo đức'];
  List<Student> _students = [];

  // Bảng điểm: studentId -> Map dữ liệu điểm
  final Map<String, _StudentMarkRow> _markRows = {};
  // Theo dõi các cột điểm có chỉnh sửa để đồng bộ tối ưu lên Backend
  final Set<String> _dirtyColumns = {};

  @override
  void initState() {
    super.initState();
    _selectedClass = widget.initialClass;
    _selectedSubject = widget.initialSubject;
    _initData();
  }

  Future<void> _initData() async {
    setState(() => _isLoading = true);

    final ctx = await _portalService.fetchTeacherContext(
      teacherId: widget.teacherId,
      teacherName: widget.teacherName,
    );
    if (ctx.teachingClasses.isNotEmpty) {
      _availableClasses = ctx.teachingClasses;
    } else if (_portalService.isDemoActive) {
      _availableClasses = [
        SchoolClass(
          id: '301',
          grade: '3',
          section: 'A',
          subjects: const ['Toán', 'Tiếng Việt', 'Đạo đức'],
        ),
        SchoolClass(
          id: '302',
          grade: '3',
          section: 'B',
          subjects: const ['Toán'],
        ),
      ];
    } else {
      _availableClasses = [];
    }

    if (_availableClasses.isNotEmpty) {
      final classExists = _availableClasses.any(
        (c) => c.name == _selectedClass,
      );
      if (!classExists) {
        _selectedClass = _availableClasses.first.name;
      }
      _updateSubjectsForClass(
        _selectedClass,
        fallbackSubjects: ctx.assignedSubjects,
      );
      await _loadStudentsAndMarks();
    } else {
      _students = [];
      _markRows.clear();
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  void _updateSubjectsForClass(
    String className, {
    List<String> fallbackSubjects = const [],
  }) {
    if (_availableClasses.isEmpty) return;
    final matched = _availableClasses.firstWhere(
      (c) => c.name == className,
      orElse: () => _availableClasses.first,
    );

    List<String> subjects = matched.subjects.toSet().toList();
    if (subjects.isEmpty && fallbackSubjects.isNotEmpty) {
      subjects = fallbackSubjects
          .map((s) => s.split('(').first.trim())
          .where((s) => s.isNotEmpty)
          .toSet()
          .toList();
    }
    if (subjects.isEmpty) {
      subjects = ['Toán'];
    }

    _availableSubjects = subjects;
    if (!_availableSubjects.contains(_selectedSubject)) {
      _selectedSubject = _availableSubjects.first;
    }
  }

  EducationLevel get _currentEducationLevel {
    for (final c in _availableClasses) {
      if (c.name == _selectedClass) {
        return EducationLevelHelper.fromGrade(c.grade);
      }
    }
    return EducationLevelHelper.fromGrade(_selectedClass);
  }

  Future<void> _loadStudentsAndMarks() async {
    _students = await _studentService.getStudentsByClass(_selectedClass);
    final serverOrCachedRows = await _marksService.fetchClassGradebook(
      className: _selectedClass,
      subject: _selectedSubject,
      semester: _selectedSemester,
    );

    _markRows.clear();
    _dirtyColumns.clear();

    if (serverOrCachedRows != null) {
      for (final r in serverOrCachedRows) {
        final sId = r['studentId']?.toString() ?? '';
        if (sId.isNotEmpty) {
          _markRows[sId] = _StudentMarkRow.fromMap(r);
        }
      }
    }

    final isDemo = _marksService.isDemoActive;
    final isFirstTimeDemo = isDemo && serverOrCachedRows == null;

    for (int i = 0; i < _students.length; i++) {
      final s = _students[i];
      if (!_markRows.containsKey(s.id)) {
        if (isFirstTimeDemo) {
          final baseScore = 7.0 + ((i * 3) % 4) * 0.5;
          _markRows[s.id] = _StudentMarkRow(
            studentId: s.id,
            studentName: s.name,
            admissionNumber: s.admissionNumber.isNotEmpty
                ? s.admissionNumber
                : 'HS${s.id}',
            tx1: (baseScore + 0.5).clamp(0.0, 10.0),
            tx2: (baseScore + 1.0).clamp(0.0, 10.0),
            tx3: baseScore.clamp(0.0, 10.0),
            tx4: i % 2 == 0 ? (baseScore + 0.5).clamp(0.0, 10.0) : null,
            gk: (baseScore + 0.5).clamp(0.0, 10.0),
            ck: _selectedSemester == 1
                ? (baseScore + 1.0).clamp(0.0, 10.0)
                : null,
            note: baseScore >= 8.0 ? 'Hoàn thành tốt' : 'Hoàn thành',
          );
        } else {
          // Chế độ thật: học sinh chưa có điểm để trống hoàn toàn, không tự bịa điểm
          _markRows[s.id] = _StudentMarkRow(
            studentId: s.id,
            studentName: s.name,
            admissionNumber: s.admissionNumber.isNotEmpty
                ? s.admissionNumber
                : 'HS${s.id}',
          );
        }
      }
    }
  }

  Future<void> _saveGradebook() async {
    setState(() => _isSaving = true);

    final rowsData = _markRows.values.map((r) => r.toMap()).toList();

    final success = await _marksService.saveGradebook(
      className: _selectedClass,
      subject: _selectedSubject,
      semester: _selectedSemester,
      rows: rowsData,
      dirtyColumns: _dirtyColumns.isNotEmpty ? Set.from(_dirtyColumns) : null,
    );

    if (!mounted) return;
    setState(() {
      _isSaving = false;
      if (success) {
        _dirtyColumns.clear();
      }
    });

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Đã lưu sổ điểm Lớp $_selectedClass môn $_selectedSubject (HK$_selectedSemester) thành công!',
          ),
          backgroundColor: AppColors.success,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không thể lưu sổ điểm lên hệ thống.'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _showEditScoreDialog(
    String studentId,
    String fieldName,
    String fieldLabel,
    double? currentValue,
  ) async {
    final row = _markRows[studentId];
    if (row == null) return;

    final result = await showDialog<_ScoreEditResult>(
      context: context,
      builder: (_) => _ScoreEditDialog(
        studentName: row.studentName,
        admissionNumber: row.admissionNumber,
        fieldLabel: fieldLabel,
        initialScore: currentValue,
      ),
    );

    if (result != null && mounted) {
      setState(() {
        row.updateField(fieldName, result.score);
        _dirtyColumns.add(fieldName);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cardBg = TeacherUiStyle.cardBg(context);
    final textMain = TeacherUiStyle.textMain(context);
    final subtleBorder = TeacherUiStyle.subtleBorder(context);
    final isPrimary = _currentEducationLevel == EducationLevel.primary;

    // Tính thống kê nhanh theo chuẩn TT27 (Tiểu học) hoặc TT22 (THCS/THPT)
    final scoredRows = _markRows.values.where((r) => r.avg != null).toList();
    final classAvg = scoredRows.isNotEmpty
        ? (scoredRows.map((r) => r.avg!).reduce((a, b) => a + b) /
              scoredRows.length)
        : 0.0;
    final topThreshold = isPrimary ? 9.0 : 8.0;
    final topCount = scoredRows
        .where((r) => (r.avg ?? 0) >= topThreshold)
        .length;
    final midCount = isPrimary
        ? scoredRows
              .where((r) => (r.avg ?? 0) >= 5.0 && (r.avg ?? 0) < 9.0)
              .length
        : scoredRows
              .where((r) => (r.avg ?? 0) >= 6.5 && (r.avg ?? 0) < 8.0)
              .length;

    final classItems = _availableClasses.map((c) => c.name).toSet().toList();
    final safeClassValue = classItems.contains(_selectedClass)
        ? _selectedClass
        : (classItems.isNotEmpty ? classItems.first : null);
    final subjectItems = _availableSubjects.toSet().toList();
    final safeSubjectValue = subjectItems.contains(_selectedSubject)
        ? _selectedSubject
        : (subjectItems.isNotEmpty ? subjectItems.first : null);

    final scaffold = Scaffold(
      appBar: AppBar(
        title: const Text('Sổ điểm & Đánh giá TT22/27'),
        backgroundColor: cardBg,
        foregroundColor: textMain,
        elevation: 0,
        actions: [
          IconButton(
            icon: _isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.primary,
                    ),
                  )
                : const Icon(Icons.save_outlined),
            tooltip: 'Lưu bảng điểm',
            onPressed: (_isSaving || _students.isEmpty) ? null : _saveGradebook,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // 1. Bộ lọc ngữ cảnh: Lớp, Môn học, Học kỳ
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: cardBg,
                    border: Border(bottom: BorderSide(color: subtleBorder)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              key: ValueKey('class_dd_$safeClassValue'),
                              initialValue: safeClassValue,
                              decoration: InputDecoration(
                                labelText: 'Lớp học',
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                isDense: true,
                              ),
                              items: classItems.map((name) {
                                return DropdownMenuItem(
                                  value: name,
                                  child: Text('Lớp $name'),
                                );
                              }).toList(),
                              onChanged: classItems.isEmpty
                                  ? null
                                  : (val) async {
                                      if (val != null &&
                                          val != _selectedClass) {
                                        setState(() {
                                          _selectedClass = val;
                                          _updateSubjectsForClass(val);
                                          _isLoading = true;
                                        });
                                        await _loadStudentsAndMarks();
                                        if (mounted) {
                                          setState(() => _isLoading = false);
                                        }
                                      }
                                    },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              key: ValueKey(
                                'subject_dd_${safeClassValue}_$safeSubjectValue',
                              ),
                              initialValue: safeSubjectValue,
                              decoration: InputDecoration(
                                labelText: 'Môn học',
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                isDense: true,
                              ),
                              items: subjectItems.map((s) {
                                return DropdownMenuItem(
                                  value: s,
                                  child: Text(s),
                                );
                              }).toList(),
                              onChanged: subjectItems.isEmpty
                                  ? null
                                  : (val) async {
                                      if (val != null &&
                                          val != _selectedSubject) {
                                        setState(() {
                                          _selectedSubject = val;
                                          _isLoading = true;
                                        });
                                        await _loadStudentsAndMarks();
                                        if (mounted) {
                                          setState(() => _isLoading = false);
                                        }
                                      }
                                    },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: SegmentedButton<int>(
                              segments: const [
                                ButtonSegment(
                                  value: 1,
                                  label: Text('Học kỳ I'),
                                ),
                                ButtonSegment(
                                  value: 2,
                                  label: Text('Học kỳ II'),
                                ),
                              ],
                              selected: {_selectedSemester},
                              onSelectionChanged: (val) async {
                                setState(() {
                                  _selectedSemester = val.first;
                                  _isLoading = true;
                                });
                                await _loadStudentsAndMarks();
                                if (mounted) {
                                  setState(() => _isLoading = false);
                                }
                              },
                              style: const ButtonStyle(
                                visualDensity: VisualDensity.compact,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // 2. Thanh thống kê nhanh sĩ số & ĐTB
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  color: TeacherUiStyle.surfaceAlt(context),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _statItem('Sĩ số', '${_students.length} HS', textMain),
                      _statItem(
                        'ĐTB Lớp',
                        classAvg > 0 ? classAvg.toStringAsFixed(1) : 'Chưa có',
                        AppColors.primary,
                      ),
                      _statItem(
                        isPrimary ? 'HT tốt (≥9.0)' : 'Tốt (≥8.0)',
                        '$topCount HS',
                        AppColors.success,
                      ),
                      _statItem(
                        isPrimary ? 'Hoàn thành' : 'Khá (6.5–7.9)',
                        '$midCount HS',
                        Colors.orange,
                      ),
                    ],
                  ),
                ),

                // 3. Bộ lọc cột điểm hiển thị
                Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _filterChip('Tất cả cột (Sổ điểm)', 'ALL'),
                      _filterChip('TX1', 'TX1'),
                      _filterChip('TX2', 'TX2'),
                      _filterChip('TX3', 'TX3'),
                      _filterChip('TX4', 'TX4'),
                      _filterChip('Giữa kỳ (GK)', 'GK'),
                      _filterChip('Cuối kỳ (CK)', 'CK'),
                    ],
                  ),
                ),

                // 4. Bảng điểm điện tử dạng DataGrid
                Expanded(
                  child: _students.isEmpty
                      ? const Center(
                          child: AppEmptyCard(
                            icon: Icons.person_off_outlined,
                            title: 'Chưa có học sinh',
                            message:
                                'Không tìm thấy danh sách học sinh trong lớp được chọn.',
                          ),
                        )
                      : SingleChildScrollView(
                          scrollDirection: Axis.vertical,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: _buildGradebookTable(
                                context,
                                isPrimary: isPrimary,
                              ),
                            ),
                          ),
                        ),
                ),
              ],
            ),
    );

    return TeacherUiStyle.wrapWebFrame(context, scaffold);
  }

  Widget _statItem(String label, String value, Color color) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 14,
            color: color,
          ),
        ),
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
      ],
    );
  }

  Widget _filterChip(String label, String code) {
    final selected = _activeAssessmentFilter == code;
    return Padding(
      padding: const EdgeInsets.only(right: 8, top: 6, bottom: 6),
      child: FilterChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => setState(() => _activeAssessmentFilter = code),
        visualDensity: VisualDensity.compact,
        selectedColor: AppColors.primary.withValues(alpha: 0.18),
        checkmarkColor: AppColors.primary,
      ),
    );
  }

  Widget _buildGradebookTable(BuildContext context, {required bool isPrimary}) {
    final cardBg = TeacherUiStyle.cardBg(context);
    final cardBorder = TeacherUiStyle.cardBorder(context);
    final textMain = TeacherUiStyle.textMain(context);

    final showAll = _activeAssessmentFilter == 'ALL';
    final showTx1 = showAll || _activeAssessmentFilter == 'TX1';
    final showTx2 = showAll || _activeAssessmentFilter == 'TX2';
    final showTx3 = showAll || _activeAssessmentFilter == 'TX3';
    final showTx4 = showAll || _activeAssessmentFilter == 'TX4';
    final showGk = showAll || _activeAssessmentFilter == 'GK';
    final showCk = showAll || _activeAssessmentFilter == 'CK';

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        border: Border.all(color: cardBorder, width: AppColors.cardBorderWidth),
        borderRadius: AppColors.cardBorderRadius,
      ),
      child: DataTable(
        columnSpacing: 16,
        horizontalMargin: 12,
        headingRowColor: WidgetStateProperty.all(
          TeacherUiStyle.surfaceAlt(context),
        ),
        headingTextStyle: TextStyle(
          fontWeight: FontWeight.bold,
          color: textMain,
          fontSize: 13,
        ),
        columns: [
          const DataColumn(label: Text('STT')),
          const DataColumn(label: Text('Họ và tên')),
          if (showTx1)
            const DataColumn(
              label: Text('TX1\n(hs1)', textAlign: TextAlign.center),
            ),
          if (showTx2)
            const DataColumn(
              label: Text('TX2\n(hs1)', textAlign: TextAlign.center),
            ),
          if (showTx3)
            const DataColumn(
              label: Text('TX3\n(hs1)', textAlign: TextAlign.center),
            ),
          if (showTx4)
            const DataColumn(
              label: Text('TX4\n(hs1)', textAlign: TextAlign.center),
            ),
          if (showGk)
            const DataColumn(
              label: Text('GK\n(hs2)', textAlign: TextAlign.center),
            ),
          if (showCk)
            const DataColumn(
              label: Text('CK\n(hs3)', textAlign: TextAlign.center),
            ),
          if (showAll)
            const DataColumn(
              label: Text('ĐTB\nHK', textAlign: TextAlign.center),
            ),
          const DataColumn(label: Text('Xếp loại')),
        ],
        rows: List.generate(_students.length, (idx) {
          final student = _students[idx];
          final row =
              _markRows[student.id] ??
              _StudentMarkRow(
                studentId: student.id,
                studentName: student.name,
                admissionNumber: student.admissionNumber,
              );

          return DataRow(
            cells: [
              DataCell(
                Text(
                  '${idx + 1}',
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
              ),
              DataCell(
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      student.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      student.admissionNumber.isNotEmpty
                          ? student.admissionNumber
                          : 'HS${student.id}',
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  ],
                ),
              ),
              if (showTx1) _buildScoreCell(student.id, 'tx1', 'TX1', row.tx1),
              if (showTx2) _buildScoreCell(student.id, 'tx2', 'TX2', row.tx2),
              if (showTx3) _buildScoreCell(student.id, 'tx3', 'TX3', row.tx3),
              if (showTx4) _buildScoreCell(student.id, 'tx4', 'TX4', row.tx4),
              if (showGk)
                _buildScoreCell(
                  student.id,
                  'gk',
                  'Giữa kỳ',
                  row.gk,
                  isHighlighted: true,
                ),
              if (showCk)
                _buildScoreCell(
                  student.id,
                  'ck',
                  'Cuối kỳ',
                  row.ck,
                  isHighlighted: true,
                ),
              if (showAll)
                DataCell(
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _getAvgColor(
                        row.avg,
                        isPrimary: isPrimary,
                      ).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      row.avg != null ? row.avg!.toStringAsFixed(1) : '—',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: _getAvgColor(row.avg, isPrimary: isPrimary),
                      ),
                    ),
                  ),
                ),
              DataCell(
                Text(
                  row.classification(isPrimary: isPrimary),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _getAvgColor(row.avg, isPrimary: isPrimary),
                  ),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  DataCell _buildScoreCell(
    String studentId,
    String fieldName,
    String fieldLabel,
    double? score, {
    bool isHighlighted = false,
  }) {
    return DataCell(
      InkWell(
        key: ValueKey('cell_${studentId}_$fieldName'),
        onTap: () =>
            _showEditScoreDialog(studentId, fieldName, fieldLabel, score),
        borderRadius: BorderRadius.circular(6),
        child: Container(
          width: 44,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isHighlighted
                ? AppColors.primary.withValues(alpha: 0.08)
                : Colors.transparent,
            border: Border.all(
              color: isHighlighted
                  ? AppColors.primary.withValues(alpha: 0.3)
                  : Colors.grey.withValues(alpha: 0.2),
            ),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            score != null ? score.toStringAsFixed(1) : '—',
            style: TextStyle(
              fontWeight: isHighlighted ? FontWeight.bold : FontWeight.normal,
              color: score != null ? null : Colors.grey,
            ),
          ),
        ),
      ),
    );
  }

  Color _getAvgColor(double? avg, {required bool isPrimary}) {
    if (avg == null) return Colors.grey;
    if (isPrimary) {
      if (avg >= 9.0) return AppColors.success;
      if (avg >= 5.0) return AppColors.primary;
      return AppColors.error;
    }
    if (avg >= 8.0) return AppColors.success;
    if (avg >= 6.5) return AppColors.primary;
    if (avg >= 5.0) return Colors.orange;
    return AppColors.error;
  }
}

class _ScoreEditResult {
  final double? score;
  const _ScoreEditResult(this.score);
}

class _ScoreEditDialog extends StatefulWidget {
  final String studentName;
  final String admissionNumber;
  final String fieldLabel;
  final double? initialScore;

  const _ScoreEditDialog({
    required this.studentName,
    required this.admissionNumber,
    required this.fieldLabel,
    required this.initialScore,
  });

  @override
  State<_ScoreEditDialog> createState() => _ScoreEditDialogState();
}

class _ScoreEditDialogState extends State<_ScoreEditDialog> {
  late final TextEditingController _controller;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.initialScore != null
          ? widget.initialScore!.toStringAsFixed(1)
          : '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final txt = _controller.text.trim().replaceAll(',', '.');
    if (txt.isEmpty) {
      Navigator.pop(context, const _ScoreEditResult(null));
      return;
    }
    final parsed = double.tryParse(txt);
    if (parsed == null || parsed < 0 || parsed > 10) {
      setState(() {
        _errorText = 'Điểm không hợp lệ! Nhập từ 0.0 đến 10.0';
      });
      return;
    }
    Navigator.pop(
      context,
      _ScoreEditResult(double.parse(parsed.toStringAsFixed(1))),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Nhập điểm: ${widget.fieldLabel}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Học sinh: ${widget.studentName} (${widget.admissionNumber})',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            autofocus: true,
            onChanged: (_) {
              if (_errorText != null) {
                setState(() => _errorText = null);
              }
            },
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: 'Điểm số (0.0 – 10.0)',
              hintText: 'Ví dụ: 8.5 hoặc 8,5',
              errorText: _errorText,
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: const Icon(Icons.clear),
                onPressed: () {
                  _controller.clear();
                  if (_errorText != null) {
                    setState(() => _errorText = null);
                  }
                },
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
          onPressed: _submit,
          child: const Text('Lưu điểm', style: TextStyle(color: Colors.white)),
        ),
      ],
    );
  }
}

/// Model dữ liệu một hàng điểm của học sinh theo TT22/TT27
class _StudentMarkRow {
  final String studentId;
  final String studentName;
  final String admissionNumber;
  double? tx1;
  double? tx2;
  double? tx3;
  double? tx4;
  double? gk;
  double? ck;
  String note;

  _StudentMarkRow({
    required this.studentId,
    required this.studentName,
    required this.admissionNumber,
    this.tx1,
    this.tx2,
    this.tx3,
    this.tx4,
    this.gk,
    this.ck,
    this.note = '',
  });

  /// Tính ĐTB môn học kỳ theo công thức TT22/TT27:
  /// ĐTB = (Tổng TX + 2*GK + 3*CK) / (Số TX + 2 + 3)
  double? get avg {
    final txList = [tx1, tx2, tx3, tx4].whereType<double>().toList();
    if (txList.isEmpty && gk == null && ck == null) return null;

    double sum = 0;
    int weights = 0;

    for (final s in txList) {
      sum += s;
      weights += 1;
    }
    if (gk != null) {
      sum += gk! * 2;
      weights += 2;
    }
    if (ck != null) {
      sum += ck! * 3;
      weights += 3;
    }

    if (weights == 0) return null;
    final raw = sum / weights;
    return double.parse(raw.toStringAsFixed(1));
  }

  /// Xếp loại chuẩn theo cấp học:
  /// - Tiểu học (TT27/2020): ≥ 9.0 Hoàn thành tốt; ≥ 5.0 Hoàn thành; < 5.0 Chưa hoàn thành
  /// - THCS/THPT (TT22/2021): ≥ 8.0 Tốt; ≥ 6.5 Khá; ≥ 5.0 Đạt; < 5.0 Chưa đạt
  String classification({required bool isPrimary}) {
    final a = avg;
    if (a == null) return 'Chưa có điểm';
    if (isPrimary) {
      if (a >= 9.0) return 'Hoàn thành tốt';
      if (a >= 5.0) return 'Hoàn thành';
      return 'Chưa hoàn thành';
    }
    if (a >= 8.0) return 'Tốt';
    if (a >= 6.5) return 'Khá';
    if (a >= 5.0) return 'Đạt';
    return 'Chưa đạt';
  }

  void updateField(String fieldName, double? value) {
    switch (fieldName) {
      case 'tx1':
        tx1 = value;
      case 'tx2':
        tx2 = value;
      case 'tx3':
        tx3 = value;
      case 'tx4':
        tx4 = value;
      case 'gk':
        gk = value;
      case 'ck':
        ck = value;
    }
  }

  Map<String, dynamic> toMap() {
    return {
      'studentId': studentId,
      'studentName': studentName,
      'admissionNumber': admissionNumber,
      'txScores': [tx1, tx2, tx3, tx4],
      'gkScore': gk,
      'ckScore': ck,
      'avg': avg,
      'note': note,
    };
  }

  factory _StudentMarkRow.fromMap(Map<String, dynamic> map) {
    final tx =
        (map['txScores'] as List<dynamic>?)
            ?.map((e) => (e as num?)?.toDouble())
            .toList() ??
        [];

    return _StudentMarkRow(
      studentId: map['studentId']?.toString() ?? '',
      studentName: map['studentName']?.toString() ?? '',
      admissionNumber: map['admissionNumber']?.toString() ?? '',
      tx1: tx.isNotEmpty ? tx[0] : null,
      tx2: tx.length > 1 ? tx[1] : null,
      tx3: tx.length > 2 ? tx[2] : null,
      tx4: tx.length > 3 ? tx[3] : null,
      gk: (map['gkScore'] as num?)?.toDouble(),
      ck: (map['ckScore'] as num?)?.toDouble(),
      note: map['note']?.toString() ?? '',
    );
  }
}
