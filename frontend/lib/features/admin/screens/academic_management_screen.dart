import 'package:ashadeep/core/services/academic_service.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/utils/constants.dart';
import 'package:material_ui/material_ui.dart';

class AcademicManagementScreen extends StatefulWidget {
  final AcademicService? academicService;

  const AcademicManagementScreen({super.key, this.academicService});

  @override
  State<AcademicManagementScreen> createState() =>
      _AcademicManagementScreenState();
}

class _AcademicManagementScreenState extends State<AcademicManagementScreen>
    with SingleTickerProviderStateMixin {
  late final AcademicService _service;
  late final TabController _tabController;

  bool _isLoading = true;
  String? _error;

  List<Map<String, dynamic>> _academicYears = [];
  List<Map<String, dynamic>> _subjects = [];
  List<Map<String, dynamic>> _assignments = [];
  List<Map<String, dynamic>> _teachers = [];
  List<Map<String, dynamic>> _classes = [];

  @override
  void initState() {
    super.initState();
    _service = widget.academicService ?? AcademicService();
    _tabController = TabController(length: 3, vsync: this);
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _service.getAcademicYears(),
        _service.getSubjects(),
        _service.getCurrentTeachingAssignments(),
        _service.getTeachersOptions(),
        _service.getClassesOptions(),
      ]);
      if (!mounted) return;
      setState(() {
        _academicYears = results[0];
        _subjects = results[1];
        _assignments = results[2];
        _teachers = results[3];
        _classes = results[4];
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.error : AppColors.success,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveWebFrame.wrap(
      context,
      Scaffold(
        backgroundColor: AppColors.backgroundOf(context),
        appBar: AppBar(
          title: const Text('Quản lý học vụ'),
          bottom: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: const [
              Tab(key: ValueKey('tab_academic_years'), text: 'Năm học'),
              Tab(key: ValueKey('tab_subjects'), text: 'Môn học'),
              Tab(key: ValueKey('tab_assignments'), text: 'Phân công'),
            ],
          ),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.error),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: _loadAll,
                            child: const Text('Thử lại'),
                          ),
                        ],
                      ),
                    ),
                  )
                : TabBarView(
                    controller: _tabController,
                    children: [
                      _buildAcademicYearsTab(),
                      _buildSubjectsTab(),
                      _buildAssignmentsTab(),
                    ],
                  ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Tab 1: Năm học
  // ---------------------------------------------------------------------------

  Widget _buildAcademicYearsTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            Text('Danh sách năm học', style: AppTextStyles.heading2(context)),
            ElevatedButton.icon(
              key: const ValueKey('btn_add_academic_year'),
              onPressed: _showCreateAcademicYearDialog,
              icon: const Icon(Icons.add),
              label: const Text('Thêm năm học'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_academicYears.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Chưa có năm học nào.'),
            ),
          )
        else
          ..._academicYears.map((ay) {
            final isCurrent = ay['isCurrent'] == true;
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                title: Text(
                  '${ay['name'] ?? ''}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  '${ay['startDate'] ?? ''} → ${ay['endDate'] ?? ''}',
                ),
                trailing: isCurrent
                    ? Chip(
                        label: const Text(
                          'Hiện tại',
                          style: TextStyle(color: Colors.white, fontSize: 12),
                        ),
                        backgroundColor: AppColors.success,
                      )
                    : TextButton(
                        onPressed: () async {
                          try {
                            await _service.setCurrentAcademicYear(
                              ay['id'] as int,
                            );
                            await _loadAll();
                            _showSnack('Đã đặt năm học hiện tại.');
                          } catch (e) {
                            _showSnack(
                              e.toString().replaceFirst('Exception: ', ''),
                              isError: true,
                            );
                          }
                        },
                        child: const Text('Đặt hiện tại'),
                      ),
              ),
            );
          }),
      ],
    );
  }

  Future<void> _showCreateAcademicYearDialog() async {
    final nameCtrl = TextEditingController();
    final startCtrl = TextEditingController(text: '2027-09-05');
    final endCtrl = TextEditingController(text: '2028-05-31');
    bool isCurrent = false;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Thêm năm học mới'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Tên năm học (VD: 2027-2028)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: startCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Ngày bắt đầu (YYYY-MM-DD)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: endCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Ngày kết thúc (YYYY-MM-DD)',
                  ),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: isCurrent,
                  onChanged: (v) =>
                      setDialogState(() => isCurrent = v ?? false),
                  title: const Text('Đặt làm năm học hiện tại'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Hủy'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && nameCtrl.text.trim().isNotEmpty) {
      try {
        await _service.createAcademicYear(
          name: nameCtrl.text.trim(),
          startDate: startCtrl.text.trim(),
          endDate: endCtrl.text.trim(),
          isCurrent: isCurrent,
        );
        await _loadAll();
        _showSnack('Đã thêm năm học mới.');
      } catch (e) {
        _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Tab 2: Môn học
  // ---------------------------------------------------------------------------

  Widget _buildSubjectsTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            Text('Danh sách môn học', style: AppTextStyles.heading2(context)),
            ElevatedButton.icon(
              key: const ValueKey('btn_add_subject'),
              onPressed: () => _showSubjectDialog(),
              icon: const Icon(Icons.add),
              label: const Text('Thêm môn học'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_subjects.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Chưa có môn học nào.'),
            ),
          )
        else
          ..._subjects.map((subj) {
            final id = subj['id'] as int;
            final code = subj['code']?.toString() ?? '';
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                title: Text(
                  '${subj['name'] ?? ''}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: code.isNotEmpty ? Text('Mã môn: $code') : null,
                trailing: Wrap(
                  spacing: 4,
                  children: [
                    IconButton(
                      tooltip: 'Sửa môn học',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => _showSubjectDialog(existing: subj),
                    ),
                    IconButton(
                      key: ValueKey('delete_subject_$id'),
                      tooltip: 'Xóa môn học',
                      icon: Icon(Icons.delete_outline, color: AppColors.error),
                      onPressed: () async {
                        try {
                          await _service.deleteSubject(id);
                          await _loadAll();
                          _showSnack('Đã xóa môn học.');
                        } catch (e) {
                          _showSnack(
                            e.toString().replaceFirst('Exception: ', ''),
                            isError: true,
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Future<void> _showSubjectDialog({Map<String, dynamic>? existing}) async {
    final nameCtrl = TextEditingController(
      text: existing?['name']?.toString() ?? '',
    );
    final codeCtrl = TextEditingController(
      text: existing?['code']?.toString() ?? '',
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Thêm môn học' : 'Sửa môn học'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const ValueKey('input_subject_name'),
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Tên môn học'),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const ValueKey('input_subject_code'),
                controller: codeCtrl,
                decoration: const InputDecoration(
                  labelText: 'Mã môn (tuỳ chọn, VD: BIO)',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            key: const ValueKey('btn_save_subject'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Lưu'),
          ),
        ],
      ),
    );

    if (confirmed == true && nameCtrl.text.trim().isNotEmpty) {
      try {
        if (existing == null) {
          await _service.createSubject(
            name: nameCtrl.text.trim(),
            code: codeCtrl.text.trim(),
          );
          _showSnack('Đã thêm môn học.');
        } else {
          await _service.updateSubject(
            existing['id'] as int,
            name: nameCtrl.text.trim(),
            code: codeCtrl.text.trim(),
          );
          _showSnack('Đã cập nhật môn học.');
        }
        await _loadAll();
      } catch (e) {
        _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Tab 3: Phân công giảng dạy
  // ---------------------------------------------------------------------------

  Widget _buildAssignmentsTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            Text(
              'Phân công giảng dạy (Năm học hiện tại)',
              style: AppTextStyles.heading2(context),
            ),
            ElevatedButton.icon(
              key: const ValueKey('btn_add_assignment'),
              onPressed: _showCreateAssignmentDialog,
              icon: const Icon(Icons.assignment_add),
              label: const Text('Thêm phân công'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_assignments.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Chưa có phân công giảng dạy nào.'),
            ),
          )
        else
          ..._assignments.map((item) {
            final id = item['id'] as int;
            final teacher =
                (item['teacher'] as Map?)?['name']?.toString() ?? 'Giáo viên';
            final schoolClass =
                (item['schoolClass'] as Map?)?['name']?.toString() ?? 'Lớp';
            final subject =
                (item['subject'] as Map?)?['name']?.toString() ?? 'Môn học';
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                title: Text(
                  '$schoolClass • $subject',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text('Giáo viên: $teacher'),
                trailing: IconButton(
                  key: ValueKey('delete_assignment_$id'),
                  tooltip: 'Xóa phân công',
                  icon: Icon(Icons.delete_outline, color: AppColors.error),
                  onPressed: () async {
                    try {
                      await _service.deleteTeachingAssignment(id);
                      await _loadAll();
                      _showSnack('Đã xóa phân công giảng dạy.');
                    } catch (e) {
                      _showSnack(
                        e.toString().replaceFirst('Exception: ', ''),
                        isError: true,
                      );
                    }
                  },
                ),
              ),
            );
          }),
      ],
    );
  }

  Future<void> _showCreateAssignmentDialog() async {
    if (_teachers.isEmpty || _classes.isEmpty || _subjects.isEmpty) {
      _showSnack(
        'Cần có đủ dữ liệu Giáo viên, Lớp học và Môn học trước khi phân công.',
        isError: true,
      );
      return;
    }

    int selectedTeacherId = _teachers.first['id'] as int;
    int selectedClassId = _classes.first['id'] as int;
    int selectedSubjectId = _subjects.first['id'] as int;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Thêm phân công giảng dạy'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  initialValue: selectedClassId,
                  decoration: const InputDecoration(labelText: 'Lớp học'),
                  items: _classes
                      .map(
                        (c) => DropdownMenuItem<int>(
                          value: c['id'] as int,
                          child: Text('${c['name'] ?? c['className'] ?? ''}'),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selectedClassId = v);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<int>(
                  initialValue: selectedSubjectId,
                  decoration: const InputDecoration(labelText: 'Môn học'),
                  items: _subjects
                      .map(
                        (s) => DropdownMenuItem<int>(
                          value: s['id'] as int,
                          child: Text('${s['name'] ?? ''}'),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selectedSubjectId = v);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<int>(
                  initialValue: selectedTeacherId,
                  decoration: const InputDecoration(labelText: 'Giáo viên'),
                  items: _teachers
                      .map(
                        (t) => DropdownMenuItem<int>(
                          value: t['id'] as int,
                          child: Text('${t['name'] ?? ''}'),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selectedTeacherId = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Hủy'),
            ),
            ElevatedButton(
              key: const ValueKey('btn_save_assignment'),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      try {
        final teacher = _teachers.firstWhere((e) => e['id'] == selectedTeacherId);
        final cls = _classes.firstWhere((e) => e['id'] == selectedClassId);
        final subj = _subjects.firstWhere((e) => e['id'] == selectedSubjectId);

        await _service.createTeachingAssignment(
          teacherId: selectedTeacherId,
          classId: selectedClassId,
          subjectId: selectedSubjectId,
          teacherName: teacher['name']?.toString(),
          className: (cls['name'] ?? cls['className'])?.toString(),
          subjectName: subj['name']?.toString(),
        );
        await _loadAll();
        _showSnack('Đã tạo phân công giảng dạy.');
      } catch (e) {
        _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
      }
    }
  }
}
