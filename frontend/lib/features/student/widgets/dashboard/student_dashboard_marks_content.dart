import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/models/markbook.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/widgets/app_card_error_with_retry.dart';
import 'package:ashadeep/features/student/widgets/marks/student_marks_tab.dart';

class StudentDashboardMarksContent extends StatelessWidget {
  final StudentMarkbook? currentMarkbook;
  final bool hasMarksError;
  final Object? error;
  final Map<String, dynamic>? profile;
  final List<Map<String, dynamic>> marks;
  final Future<void> Function() onRefresh;
  final VoidCallback onRetry;

  const StudentDashboardMarksContent({
    super.key,
    required this.currentMarkbook,
    required this.hasMarksError,
    required this.error,
    required this.profile,
    required this.marks,
    required this.onRefresh,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final markbook = currentMarkbook;
    if (markbook == null) {
      // Nếu có error từ dashboard (401/403/404/423), hiện card lỗi ngay.
      if (error != null) {
        return Center(
          child: AppCardErrorWithRetry(
            title: 'Không thể tải học bạ',
            onRetry: onRetry,
            error: error,
          ),
        );
      }
      // Không có học bạ thật: phân biệt lỗi request với chưa có dữ liệu.
      // Lỗi tải giữ nguyên thẻ lỗi + thử lại; chưa có dữ liệu thì vẫn hiển thị
      // sổ điểm (lưới mặc định) với dữ liệu rỗng để không mất khung bảng.
      if (hasMarksError) {
        return RefreshIndicator(
          color: AppColors.primary,
          onRefresh: onRefresh,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            children: [
              AppCardErrorWithRetry(
                title: 'Không thể tải học bạ',
                message: 'Không thể kết nối máy chủ để tải học bạ của em.',
                onRetry: onRetry,
              ),
            ],
          ),
        );
      }

      final profileData = profile;
      final emptyMarkbook = StudentMarkbook(
        studentId: (profileData?['studentId'] as num?)?.toInt() ?? 0,
        studentName: profileData?['fullName']?.toString() ?? 'Học sinh',
        educationLevel: profileData?['educationLevel']?.toString() ?? 'PRIMARY',
        educationLevelDisplayName:
            profileData?['educationLevelDisplayName']?.toString() ?? 'Tiểu học',
        className: profileData?['className']?.toString(),
        schoolName: profileData?['schoolName']?.toString(),
        subjects: const [],
      );
      final classTeacher = profileData?['classTeacher']?.toString() ?? '';

      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.2),
                ),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, size: 16, color: AppColors.primary),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Chưa có dữ liệu học bạ. Nhà trường chưa cập nhật điểm.',
                      style: TextStyle(fontSize: 12, color: AppColors.textSub),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: StudentMarksTab(
              markbook: emptyMarkbook,
              level: emptyMarkbook.educationLevel,
              classTeacher: classTeacher,
              rawMarks: marks,
              onRefresh: onRefresh,
            ),
          ),
        ],
      );
    }
    final classTeacher = profile?['classTeacher']?.toString() ?? '';
    return StudentMarksTab(
      markbook: markbook,
      level: markbook.educationLevel,
      classTeacher: classTeacher,
      rawMarks: marks,
      onRefresh: onRefresh,
    );
  }
}
