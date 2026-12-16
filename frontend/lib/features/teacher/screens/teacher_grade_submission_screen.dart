import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/services/homework_service.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/features/teacher/widgets/teacher_identity_card.dart';

class TeacherGradeSubmissionScreen extends StatefulWidget {
  final int submissionId;

  const TeacherGradeSubmissionScreen({super.key, required this.submissionId});

  @override
  State<TeacherGradeSubmissionScreen> createState() =>
      _TeacherGradeSubmissionScreenState();
}

class _TeacherGradeSubmissionScreenState
    extends State<TeacherGradeSubmissionScreen> {
  final _service = HomeworkService();
  bool _isLoading = true;
  bool _isSaving = false;

  Map<String, dynamic>? _submission;
  final TextEditingController _feedbackController = TextEditingController();
  final Map<int, TextEditingController> _scoreControllers =
      {}; // answerId -> score
  final Map<int, TextEditingController> _noteControllers =
      {}; // answerId -> note

  @override
  void initState() {
    super.initState();
    _fetchDetails();
  }

  @override
  void dispose() {
    _feedbackController.dispose();
    for (final c in _scoreControllers.values) {
      c.dispose();
    }
    for (final c in _noteControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _fetchDetails() async {
    setState(() => _isLoading = true);
    final data = await _service.getSubmissionDetails(widget.submissionId);
    if (!mounted) return;

    if (data != null) {
      _submission = data;
      _feedbackController.text = data['teacherFeedback'] ?? '';

      final answers = data['answers'] as List<dynamic>? ?? [];
      for (final a in answers) {
        final aId = a['id'] as int;
        final score = a['score'];
        final note = a['teacherNote'] ?? '';

        _scoreControllers[aId] = TextEditingController(
          text: score != null ? score.toString() : '',
        );
        _noteControllers[aId] = TextEditingController(text: note);
      }
    }
    setState(() => _isLoading = false);
  }

  Future<void> _submitGrade() async {
    if (_submission == null) return;

    final answers = _submission!['answers'] as List<dynamic>? ?? [];
    final List<Map<String, dynamic>> answerGrades = [];

    for (final a in answers) {
      final aId = a['id'] as int;
      final isAuto = a['isAutoGraded'] == true;
      final q = a['question'] as Map<String, dynamic>? ?? {};
      final maxPoints = (q['points'] as num?)?.toDouble() ?? 10.0;
      final scoreText = (_scoreControllers[aId]?.text ?? '').trim().replaceAll(
        ',',
        '.',
      );
      final note = _noteControllers[aId]?.text.trim() ?? '';

      double? scoreVal;
      if (scoreText.isNotEmpty) {
        scoreVal = double.tryParse(scoreText);
        if (!isAuto &&
            (scoreVal == null || scoreVal < 0 || scoreVal > maxPoints)) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Điểm câu tự luận phải nằm trong khoảng 0 đến $maxPoints.',
              ),
              backgroundColor: AppColors.error,
            ),
          );
          return;
        }
      }

      answerGrades.add({
        'answerId': aId,
        'score': scoreVal,
        'teacherNote': note,
      });
    }

    setState(() => _isSaving = true);
    final res = await _service.gradeSubmission(
      submissionId: widget.submissionId,
      teacherFeedback: _feedbackController.text.trim(),
      answerGrades: answerGrades,
    );
    if (!mounted) return;
    setState(() => _isSaving = false);

    if (res['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã lưu kết quả chấm điểm!'),
          backgroundColor: AppColors.success,
        ),
      );
      Navigator.pop(context, true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['message'] ?? 'Lỗi khi lưu điểm.'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cardBg = TeacherUiStyle.cardBg(context);
    final textMain = TeacherUiStyle.textMain(context);

    if (_isLoading) {
      final loadingScaffold = Scaffold(
        backgroundColor: TeacherUiStyle.surfaceAlt(context),
        appBar: AppBar(
          title: const Text('Chấm bài học sinh'),
          backgroundColor: cardBg,
          foregroundColor: textMain,
          elevation: 0,
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
      return TeacherUiStyle.wrapWebFrame(context, loadingScaffold);
    }

    if (_submission == null) {
      final errorScaffold = Scaffold(
        backgroundColor: TeacherUiStyle.surfaceAlt(context),
        appBar: AppBar(
          title: const Text('Chấm bài học sinh'),
          backgroundColor: cardBg,
          foregroundColor: textMain,
          elevation: 0,
        ),
        body: const Center(child: Text('Không thể tải bài làm.')),
      );
      return TeacherUiStyle.wrapWebFrame(context, errorScaffold);
    }

    final student = _submission!['student'] as Map<String, dynamic>? ?? {};
    final studentName = student['name'] ?? 'Học sinh';
    final assignment =
        _submission!['assignment'] as Map<String, dynamic>? ?? {};
    final homework = assignment['homework'] as Map<String, dynamic>? ?? {};
    final hwTitle = homework['title'] ?? 'Bài tập';
    final answers = _submission!['answers'] as List<dynamic>? ?? [];
    final autoScore = _submission!['autoScore'] ?? 0.0;
    final finalScore = _submission!['finalScore'];
    final status = _submission!['status'] ?? 'SUBMITTED';

    final scaffold = Scaffold(
      backgroundColor: TeacherUiStyle.surfaceAlt(context),
      appBar: AppBar(
        title: Text('Chấm bài: $studentName'),
        backgroundColor: cardBg,
        foregroundColor: textMain,
        elevation: 0,
      ),
      body: Column(
        children: [
          // Banner thông tin
          Container(
            padding: const EdgeInsets.all(16),
            color: AppColors.primary.withValues(alpha: 0.08),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hwTitle,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: textMain,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Điểm trắc nghiệm tự chấm: $autoScore đ',
                        style: TextStyle(
                          fontSize: 13,
                          color: TeacherUiStyle.textSub(context),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: status == 'GRADED'
                        ? Colors.green.withValues(alpha: 0.15)
                        : Colors.purple.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    status == 'GRADED' ? 'Điểm: $finalScore đ' : 'Chờ chấm',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: status == 'GRADED' ? Colors.green : Colors.purple,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Danh sách các câu hỏi & câu trả lời
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (int i = 0; i < answers.length; i++)
                  _buildAnswerItem(answers[i], i + 1),
                const SizedBox(height: 16),
                Text(
                  'Lời phê chung của giáo viên:',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: textMain,
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _feedbackController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText:
                        'Nhập nhận xét tổng quan cho bài làm của học sinh...',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: cardBg,
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),

          // Bottom Bar
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardBg,
              border: Border(
                top: BorderSide(color: TeacherUiStyle.subtleBorder(context)),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isSaving ? null : _submitGrade,
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check_circle_rounded),
                label: const Text(
                  'Hoàn tất chấm điểm',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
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

  Widget _buildAnswerItem(Map<String, dynamic> ans, int order) {
    final aId = ans['id'] as int;
    final q = ans['question'] as Map<String, dynamic>? ?? {};
    final qType = q['questionType'] as String? ?? 'ESSAY';
    final content = q['content'] ?? '';
    final maxPoints = q['points'] ?? 1.0;
    final isAuto = ans['isAutoGraded'] == true;
    final ansText = ans['answerText'] as String?;
    final selectedOpts = ans['selectedOptions'] as List<dynamic>? ?? [];

    final cardBg = TeacherUiStyle.cardBg(context);
    final cardBorder = TeacherUiStyle.cardBorder(context);
    final textMain = TeacherUiStyle.textMain(context);
    final textSub = TeacherUiStyle.textSub(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        border: Border.all(color: cardBorder, width: AppColors.cardBorderWidth),
        borderRadius: AppColors.cardBorderRadius,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Câu $order ($qType)',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: textMain,
                ),
              ),
              Text(
                'Tối đa: $maxPoints đ',
                style: TextStyle(fontSize: 12, color: textSub),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            content,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: textMain,
            ),
          ),
          const SizedBox(height: 10),
          if (isAuto) ...[
            Text(
              'Lựa chọn của học sinh: ${selectedOpts.map((o) => o['option']?['content']).join(', ')}',
              style: TextStyle(fontSize: 13, color: textMain),
            ),
            const SizedBox(height: 4),
            Text(
              'Điểm tự chấm: ${_scoreControllers[aId]?.text ?? 0.0} đ',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.green,
              ),
            ),
          ] else ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: TeacherUiStyle.surfaceAlt(context),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                (ansText != null && ansText.isNotEmpty)
                    ? ansText
                    : '(Học sinh không nhập nội dung)',
                style: TextStyle(fontSize: 13, color: textMain),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                SizedBox(
                  width: 120,
                  child: TextFormField(
                    controller: _scoreControllers[aId],
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Điểm câu này',
                      hintText: 'VD: 4.5',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _noteControllers[aId],
                    decoration: InputDecoration(
                      labelText: 'Ghi chú cho học sinh',
                      hintText: 'Nhận xét câu này...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
