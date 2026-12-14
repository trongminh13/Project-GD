import 'package:flutter/material.dart';
import 'package:ashadeep/core/services/homework_service.dart';
import 'package:ashadeep/core/services/school_class_service.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/widgets/app_empty_card.dart';
import 'package:ashadeep/core/widgets/homework_card.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/features/teacher/screens/teacher_create_homework_screen.dart';
import 'package:ashadeep/features/teacher/screens/teacher_grade_submission_screen.dart';
import 'package:ashadeep/features/teacher/widgets/teacher_identity_card.dart';

class TeacherHomeworkListScreen extends StatefulWidget {
  final bool populateDemoData;
  final List<dynamic>? initialHomeworkList;
  final List<dynamic>? initialAssignmentsList;

  const TeacherHomeworkListScreen({
    super.key,
    this.populateDemoData = true,
    this.initialHomeworkList,
    this.initialAssignmentsList,
  });

  @override
  State<TeacherHomeworkListScreen> createState() =>
      _TeacherHomeworkListScreenState();
}

class _TeacherHomeworkListScreenState extends State<TeacherHomeworkListScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _service = HomeworkService();

  bool _isLoading = true;
  List<dynamic> _homeworkList = [];
  List<dynamic> _assignmentsList = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);

    if (widget.initialHomeworkList != null ||
        widget.initialAssignmentsList != null) {
      if (mounted) {
        setState(() {
          _homeworkList = List.from(widget.initialHomeworkList ?? []);
          _assignmentsList = List.from(widget.initialAssignmentsList ?? []);
          _isLoading = false;
        });
      }
      return;
    }

    if (_service.isDemoActive && !widget.populateDemoData) {
      if (mounted) {
        setState(() {
          _homeworkList = [];
          _assignmentsList = [];
          _isLoading = false;
        });
      }
      return;
    }

    final hw = await _service.getTeacherHomework();
    final asg = await _service.getTeacherAssignments();
    if (!mounted) return;
    setState(() {
      _homeworkList = hw;
      _assignmentsList = asg;
      _isLoading = false;
    });
  }

  String _formatClassName(Map<String, dynamic> sc) {
    final grade = (sc['grade'] ?? '').toString().trim();
    final section = (sc['section'] ?? '').toString().trim();
    if (grade.isEmpty && section.isEmpty) return '';
    return '$grade$section';
  }

  void _showAssignDialog(Map<String, dynamic> hw) {
    final allClasses = ClassService().getAllClasses();
    final hasCachedClasses = allClasses.isNotEmpty;
    final mockClasses = [
      {'id': 301, 'display': 'Lớp 3A (GVCN)', 'grade': '3', 'section': 'A'},
      {'id': 302, 'display': 'Lớp 3B (Bộ môn)', 'grade': '3', 'section': 'B'},
      {'id': 303, 'display': 'Lớp 5C', 'grade': '5', 'section': 'C'},
    ];
    int? selectedClassId = hasCachedClasses
        ? int.tryParse(allClasses.first.id)
        : (mockClasses.first['id'] as int);
    DateTime selectedDate = DateTime.now().add(const Duration(days: 7));

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Giao bài: ${hw['title']}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                initialValue: selectedClassId,
                decoration: const InputDecoration(
                  labelText: 'Lớp nhận bài',
                  border: OutlineInputBorder(),
                ),
                items: hasCachedClasses
                    ? allClasses
                          .map(
                            (c) => DropdownMenuItem<int>(
                              value: int.tryParse(c.id),
                              child: Text('Lớp ${c.grade}${c.section}'.trim()),
                            ),
                          )
                          .toList()
                    : mockClasses
                          .map(
                            (m) => DropdownMenuItem<int>(
                              value: m['id'] as int,
                              child: Text(m['display'] as String),
                            ),
                          )
                          .toList(),
                onChanged: (v) {
                  setDialogState(() => selectedClassId = v);
                },
              ),
              const SizedBox(height: 16),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Hạn nộp bài:'),
                subtitle: Text(
                  '${selectedDate.day}/${selectedDate.month}/${selectedDate.year} 23:59',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                trailing: const Icon(
                  Icons.calendar_month,
                  color: AppColors.primary,
                ),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: selectedDate,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 90)),
                  );
                  if (picked != null) {
                    setDialogState(() => selectedDate = picked);
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Hủy'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
              ),
              onPressed: () async {
                Navigator.pop(ctx);

                String? grade;
                String? section;
                if (hasCachedClasses) {
                  final matched = allClasses
                      .where((c) => int.tryParse(c.id) == selectedClassId)
                      .firstOrNull;
                  grade = matched?.grade;
                  section = matched?.section;
                } else {
                  final matched = mockClasses
                      .where((m) => m['id'] == selectedClassId)
                      .firstOrNull;
                  grade = matched?['grade'] as String?;
                  section = matched?['section'] as String?;
                }

                final res = await _service.assignHomework(
                  homeworkId: hw['id'] as int,
                  classId: selectedClassId ?? 301,
                  dueDate: selectedDate.toIso8601String(),
                  classGrade: grade,
                  classSection: section,
                );
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        res['success'] == true
                            ? 'Đã giao bài cho lớp thành công!'
                            : res['message'] ?? 'Lỗi khi giao bài.',
                      ),
                      backgroundColor: res['success'] == true
                          ? AppColors.success
                          : AppColors.error,
                    ),
                  );
                  _loadData();
                }
              },
              child: const Text(
                'Giao ngay',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showSubmissionsSheet(Map<String, dynamic> asg) {
    final assignmentId = asg['id'] as int;
    final hw = asg['homework'] as Map<String, dynamic>? ?? {};
    final sc = asg['schoolClass'] as Map<String, dynamic>? ?? {};
    final className = _formatClassName(sc);
    final isDesktop = ResponsiveWebFrame.isDesktop(context);

    Widget buildBody(BuildContext ctx) {
      return FutureBuilder<List<dynamic>>(
        future: _service.getAssignmentSubmissions(assignmentId),
        builder: (ctx, snapshot) {
          return Container(
            height: isDesktop ? 520 : MediaQuery.of(context).size.height * 0.75,
            padding: EdgeInsets.all(isDesktop ? 22 : 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!isDesktop) ...[
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Bài làm Lớp $className: ${hw['title']}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    if (isDesktop)
                      IconButton(
                        icon: const Icon(Icons.close),
                        tooltip: 'Đóng',
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (snapshot.connectionState == ConnectionState.waiting)
                  const Expanded(
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (!snapshot.hasData || snapshot.data!.isEmpty)
                  const Expanded(
                    child: Center(
                      child: Text('Chưa có học sinh nào nộp bài.'),
                    ),
                  )
                else
                  Expanded(
                    child: ListView.separated(
                      itemCount: snapshot.data!.length,
                      separatorBuilder: (_, _) => const Divider(),
                      itemBuilder: (ctx, idx) {
                        final sub =
                            snapshot.data![idx] as Map<String, dynamic>;
                        final subId = sub['id'] as int;
                        final student =
                            sub['student'] as Map<String, dynamic>? ?? {};
                        final studentName = student['name'] ?? 'Học sinh';
                        final status = sub['status'] ?? 'IN_PROGRESS';
                        final autoScore = sub['autoScore'] ?? 0.0;
                        final finalScore = sub['finalScore'];

                        Color sColor = Colors.orange;
                        String sText = 'Đang làm bài';
                        if (status == 'SUBMITTED') {
                          sColor = Colors.purple;
                          sText = 'Đã nộp (Chờ chấm)';
                        } else if (status == 'GRADED') {
                          sColor = AppColors.success;
                          sText = 'Đã chấm: $finalScore đ';
                        }

                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: sColor.withValues(alpha: 0.15),
                            child: Icon(Icons.person, color: sColor),
                          ),
                          title: Text(
                            studentName,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: Text(
                            'Tự động: $autoScore đ • Trạng thái: $sText',
                          ),
                          trailing: status == 'SUBMITTED'
                              ? ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primary,
                                  ),
                                  child: const Text(
                                    'Chấm bài',
                                    style: TextStyle(color: Colors.white),
                                  ),
                                  onPressed: () {
                                    Navigator.pop(ctx);
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            TeacherGradeSubmissionScreen(
                                              submissionId: subId,
                                            ),
                                      ),
                                    ).then((_) => _loadData());
                                  },
                                )
                              : const Icon(
                                  Icons.chevron_right,
                                  color: Colors.grey,
                                ),
                          onTap: () {
                            Navigator.pop(ctx);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => TeacherGradeSubmissionScreen(
                                  submissionId: subId,
                                ),
                              ),
                            ).then((_) => _loadData());
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          );
        },
      );
    }

    if (isDesktop) {
      showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: buildBody(ctx),
          ),
        ),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: buildBody,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cardBg = TeacherUiStyle.cardBg(context);
    final textMain = TeacherUiStyle.textMain(context);

    final scaffold = Scaffold(
      backgroundColor: TeacherUiStyle.surfaceAlt(context),
      appBar: AppBar(
        title: const Text('Quản lý Bài tập & LMS'),
        backgroundColor: cardBg,
        foregroundColor: textMain,
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: Colors.grey,
          indicatorColor: AppColors.primary,
          tabs: const [
            Tab(icon: Icon(Icons.library_books), text: 'Kho Bài Tập'),
            Tab(icon: Icon(Icons.assignment_turned_in), text: 'Lớp Đã Giao'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [_buildHomeworkTab(), _buildAssignmentsTab()],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const TeacherCreateHomeworkScreen(),
            ),
          ).then((_) => _loadData());
        },
        backgroundColor: AppColors.primary,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text(
          'Soạn bài mới',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
    );

    return TeacherUiStyle.wrapWebFrame(context, scaffold);
  }

  Widget _buildHomeworkTab() {
    if (_homeworkList.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: AppEmptyCard(
            icon: Icons.menu_book,
            title: 'Chưa có bài tập nào được soạn',
            message:
                'Nhấn "Soạn bài mới" để tạo bài tập đầu tiên cho lớp của bạn.',
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _homeworkList.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final hw = _homeworkList[index] as Map<String, dynamic>;
        final createdAt = (hw['createdAt'] ?? '').toString().split('T').first;
        final cardData = <String, dynamic>{
          ...hw,
          'dueDate': createdAt.isNotEmpty ? 'Ngày tạo $createdAt' : null,
        };
        return HomeworkCard(
          data: cardData,
          mode: HomeworkCardMode.teacherGrade,
          primaryActionLabel: 'Giao bài',
          onPrimaryAction: () => _showAssignDialog(hw),
        );
      },
    );
  }

  Widget _buildAssignmentsTab() {
    if (_assignmentsList.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: AppEmptyCard(
            icon: Icons.assignment_outlined,
            title: 'Chưa có bài tập nào được giao cho lớp',
            message:
                'Chọn một bài tập trong tab "Kho Bài Tập" và nhấn "Giao bài cho Lớp".',
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _assignmentsList.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final asg = _assignmentsList[index] as Map<String, dynamic>;
        final hw = asg['homework'] as Map<String, dynamic>? ?? {};
        final sc = asg['schoolClass'] as Map<String, dynamic>? ?? {};
        final className = _formatClassName(sc);
        final dueDate = (asg['dueDate'] ?? '').toString().split('T').first;
        final subj = hw['subject'] is Map
            ? hw['subject']['name']
            : (hw['subjectName'] ?? 'Môn học');

        final cardData = <String, dynamic>{
          'id': asg['id'],
          'title': hw['title'] ?? 'Bài tập',
          'subjectName': className.isNotEmpty
              ? '$subj · Lớp $className'
              : '$subj',
          'dueDate': dueDate.isNotEmpty ? dueDate : 'Không giới hạn',
        };

        return HomeworkCard(
          data: cardData,
          mode: HomeworkCardMode.teacherGrade,
          primaryActionLabel: 'Xem bài nộp',
          onPrimaryAction: () => _showSubmissionsSheet(asg),
          onCardTap: () => _showSubmissionsSheet(asg),
        );
      },
    );
  }
}
