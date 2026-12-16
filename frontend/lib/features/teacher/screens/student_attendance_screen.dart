import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:ashadeep/core/services/attendance_service.dart';
import 'package:ashadeep/core/services/student_service.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/widgets/app_empty_card.dart';
import 'package:ashadeep/features/teacher/widgets/teacher_identity_card.dart';
import 'package:ashadeep/core/models/student.dart';

class StudentAttendanceScreen extends StatefulWidget {
  final String classId;
  final String classKey;
  final String className;

  const StudentAttendanceScreen({
    super.key,
    this.classId = '301',
    this.classKey = '3-A',
    this.className = 'Lớp 3A',
  });

  @override
  State<StudentAttendanceScreen> createState() =>
      _StudentAttendanceScreenState();
}

class _StudentAttendanceScreenState extends State<StudentAttendanceScreen> {
  List<Student> _students = [];
  final Map<String, bool> _attendance = {};
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadStudents();
  }

  Future<void> _loadStudents() async {
    setState(() => _isLoading = true);
    final queryKey = widget.classKey.trim().isNotEmpty
        ? widget.classKey
        : (widget.className.trim().isNotEmpty
              ? widget.className
              : widget.classId);
    final fetchedStudents = await StudentService().getStudentsByClass(queryKey);
    if (!mounted) return;
    setState(() {
      _students = fetchedStudents;
      for (final student in _students) {
        _attendance.putIfAbsent(student.id, () => true);
      }
      _isLoading = false;
    });
  }

  void _markAllPresent() {
    setState(() {
      for (final student in _students) {
        _attendance[student.id] = true;
      }
    });
  }

  Future<void> _submitAttendance() async {
    if (_students.isEmpty || _isSaving) return;
    setState(() => _isSaving = true);

    final parsedId = int.tryParse(widget.classId);
    final success = await AttendanceService().submitClassAttendance(
      widget.classKey.isNotEmpty ? widget.classKey : widget.className,
      DateTime.now().toIso8601String(),
      _attendance,
      classId: parsedId,
    );

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (success) {
      final absentCount = _attendance.values.where((v) => !v).length;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            absentCount == 0
                ? 'Đã lưu điểm danh: tất cả ${_students.length} học sinh có mặt.'
                : 'Đã lưu điểm danh ($absentCount học sinh vắng mặt).',
          ),
          backgroundColor: AppColors.success,
        ),
      );
      Navigator.pop(context, true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không thể lưu dữ liệu điểm danh lên máy chủ.'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = DateFormat('dd/MM/yyyy').format(DateTime.now());
    final presentCount = _attendance.values.where((v) => v).length;
    final absentCount = _students.length - presentCount;

    final cardBg = TeacherUiStyle.cardBg(context);
    final textMain = TeacherUiStyle.textMain(context);
    final textSub = TeacherUiStyle.textSub(context);
    final primary = TeacherUiStyle.primary(context);

    final scaffold = Scaffold(
      appBar: AppBar(
        backgroundColor: cardBg,
        foregroundColor: textMain,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${widget.className} — Điểm danh',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            Text('Ngày $today', style: TextStyle(fontSize: 12, color: textSub)),
          ],
        ),
        actions: [
          if (_students.isNotEmpty)
            TextButton(
              onPressed: _markAllPresent,
              child: Text(
                'Có mặt tất cả',
                style: TextStyle(color: primary, fontWeight: FontWeight.w600),
              ),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _students.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(16),
              child: AppEmptyCard(
                icon: Icons.groups_outlined,
                title: 'Chưa có học sinh',
                message: 'Chưa có danh sách học sinh trong lớp này.',
              ),
            )
          : Column(
              children: [
                Container(
                  margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: cardBg,
                    border: Border.all(
                      color: TeacherUiStyle.cardBorder(context),
                      width: AppColors.cardBorderWidth,
                    ),
                    borderRadius: AppColors.cardBorderRadius,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _statItem('Sĩ số', '${_students.length}', textMain),
                      _statItem('Có mặt', '$presentCount', AppColors.success),
                      _statItem('Vắng', '$absentCount', AppColors.error),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _students.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final student = _students[index];
                      final isPresent = _attendance[student.id] ?? true;
                      final studentDisplay = student.name.trim().isNotEmpty
                          ? student.name
                          : 'Học sinh #${index + 1}';
                      final codeDisplay =
                          student.admissionNumber.trim().isNotEmpty
                          ? 'Mã HS: ${student.admissionNumber}'
                          : 'Mã số: ${student.id}';

                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: cardBg,
                          border: Border.all(
                            color: TeacherUiStyle.cardBorder(context),
                            width: AppColors.cardBorderWidth,
                          ),
                          borderRadius: AppColors.cardBorderRadius,
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: isPresent
                                  ? AppColors.success.withValues(alpha: 0.12)
                                  : AppColors.error.withValues(alpha: 0.12),
                              child: Text(
                                '${index + 1}',
                                style: TextStyle(
                                  color: isPresent
                                      ? AppColors.success
                                      : AppColors.error,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    studentDisplay,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: textMain,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    codeDisplay,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: textSub,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            _statusChip(
                              label: 'Có mặt',
                              active: isPresent,
                              activeColor: AppColors.success,
                              onTap: () => setState(
                                () => _attendance[student.id] = true,
                              ),
                            ),
                            const SizedBox(width: 6),
                            _statusChip(
                              label: 'Vắng',
                              active: !isPresent,
                              activeColor: AppColors.error,
                              onTap: () => setState(
                                () => _attendance[student.id] = false,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: cardBg,
                    border: Border(
                      top: BorderSide(
                        color: TeacherUiStyle.subtleBorder(context),
                      ),
                    ),
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        shape: const RoundedRectangleBorder(
                          borderRadius: AppColors.cardBorderRadius,
                        ),
                      ),
                      onPressed: _isSaving ? null : _submitAttendance,
                      child: _isSaving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Lưu điểm danh',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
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

  Widget _statItem(String label, String value, Color valueColor) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: valueColor,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: TeacherUiStyle.textSub(context),
          ),
        ),
      ],
    );
  }

  Widget _statusChip({
    required String label,
    required bool active,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: active ? activeColor : TeacherUiStyle.surfaceAlt(context),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active ? activeColor : TeacherUiStyle.subtleBorder(context),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : TeacherUiStyle.textSub(context),
          ),
        ),
      ),
    );
  }
}
