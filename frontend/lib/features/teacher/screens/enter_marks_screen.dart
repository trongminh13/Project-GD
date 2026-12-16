import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/services/marks_service.dart';
import 'package:ashadeep/core/services/student_service.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/features/teacher/widgets/teacher_identity_card.dart';
import 'package:ashadeep/core/models/assessment.dart';
import 'package:ashadeep/core/models/student.dart';

class EnterMarksScreen extends StatefulWidget {
  final Assessment assessment;
  const EnterMarksScreen({super.key, required this.assessment});

  @override
  State<EnterMarksScreen> createState() => _EnterMarksScreenState();
}

class _EnterMarksScreenState extends State<EnterMarksScreen> {
  List<Student> _filteredStudents = [];
  final Map<String, TextEditingController> _marksControllers = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadStudents();
  }

  Future<void> _loadStudents() async {
    setState(() => _isLoading = true);
    final cName = widget.assessment.className;
    final fetchedStudents = await StudentService().getStudentsByClass(cName);
    if (mounted) {
      setState(() {
        _filteredStudents = fetchedStudents;
        for (var s in _filteredStudents) {
          _marksControllers[s.id] = TextEditingController();
        }
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    for (var controller in _marksControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cardBg = TeacherUiStyle.cardBg(context);
    final textMain = TeacherUiStyle.textMain(context);
    final textSub = TeacherUiStyle.textSub(context);

    final scaffold = Scaffold(
      appBar: AppBar(
        title: Text('Nhập điểm: ${widget.assessment.title}'),
        backgroundColor: cardBg,
        foregroundColor: textMain,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  color: TeacherUiStyle.surfaceAlt(context),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Lớp: ${widget.assessment.className} — Môn: ${widget.assessment.subject}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: textMain,
                        ),
                      ),
                      Text(
                        'Thang điểm: ${widget.assessment.maxMarks}',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _filteredStudents.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final student = _filteredStudents[index];
                      return Container(
                        padding: const EdgeInsets.all(12),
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
                              backgroundColor: AppColors.primary.withValues(
                                alpha: 0.12,
                              ),
                              child: Text(
                                '${index + 1}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    student.name,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                      color: textMain,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    student.admissionNumber.isNotEmpty
                                        ? student.admissionNumber
                                        : 'HS${student.id}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: textSub,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: 80,
                              child: TextField(
                                controller: _marksControllers[student.id],
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                                decoration: InputDecoration(
                                  hintText: '/${widget.assessment.maxMarks}',
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 8,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  isDense: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: AppColors.cardBorderRadius,
                        ),
                      ),
                      onPressed: widget.assessment.isLocked
                          ? null
                          : () async {
                              bool isValid = true;
                              for (var controller in _marksControllers.values) {
                                final text = controller.text.trim().replaceAll(
                                  ',',
                                  '.',
                                );
                                if (text.isNotEmpty) {
                                  final val = double.tryParse(text);
                                  if (val == null ||
                                      val < 0 ||
                                      val > widget.assessment.maxMarks) {
                                    isValid = false;
                                    break;
                                  }
                                }
                              }

                              if (!isValid) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Vui lòng kiểm tra lại điểm. Điểm không được vượt quá thang điểm.',
                                    ),
                                    backgroundColor: AppColors.error,
                                  ),
                                );
                                return;
                              }

                              final Map<String, double> marksData = {};
                              for (var entry in _marksControllers.entries) {
                                final normalized = entry.value.text
                                    .trim()
                                    .replaceAll(',', '.');
                                if (normalized.isNotEmpty) {
                                  marksData[entry.key] = double.parse(
                                    normalized,
                                  );
                                }
                              }

                              final success = await MarksService()
                                  .uploadClassMarks(
                                    widget.assessment.className,
                                    widget.assessment.id,
                                    marksData,
                                    subject: widget.assessment.subject,
                                    maxMarks: widget.assessment.maxMarks,
                                  );

                              if (!context.mounted) return;
                              if (success) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Đã lưu điểm cho học sinh thành công!',
                                    ),
                                    backgroundColor: AppColors.success,
                                  ),
                                );
                                Navigator.pop(context);
                              } else {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Không thể lưu điểm lên hệ thống.',
                                    ),
                                    backgroundColor: AppColors.error,
                                  ),
                                );
                              }
                            },
                      icon: const Icon(Icons.check, color: Colors.white),
                      label: const Text(
                        'Lưu điểm',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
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
}
