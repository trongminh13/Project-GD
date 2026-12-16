import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/services/leave_request_service.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/widgets/app_empty_card.dart';
import 'package:ashadeep/features/teacher/widgets/teacher_identity_card.dart';

class TeacherLeaveApprovalScreen extends StatefulWidget {
  const TeacherLeaveApprovalScreen({super.key});

  @override
  State<TeacherLeaveApprovalScreen> createState() =>
      _TeacherLeaveApprovalScreenState();
}

class _TeacherLeaveApprovalScreenState
    extends State<TeacherLeaveApprovalScreen> {
  bool _isLoading = true;
  List<dynamic> _pendingList = [];

  @override
  void initState() {
    super.initState();
    _loadPendingRequests();
  }

  Future<void> _loadPendingRequests() async {
    setState(() => _isLoading = true);
    final list = await LeaveRequestService().getPendingRequestsForTeacher();
    if (mounted) {
      setState(() {
        _pendingList = list;
        _isLoading = false;
      });
    }
  }

  Future<void> _showReviewDialog(
    int requestId,
    String studentName,
    String decision,
  ) async {
    final noteController = TextEditingController();
    final isApprove = decision == 'APPROVED';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isApprove ? 'Duyệt đơn nghỉ phép' : 'Từ chối đơn nghỉ phép',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Học sinh: $studentName'),
            const SizedBox(height: 12),
            TextField(
              controller: noteController,
              decoration: InputDecoration(
                labelText: 'Ghi chú của giáo viên (tùy chọn)',
                hintText: isApprove
                    ? 'Đồng ý, chúc em sớm khỏe!'
                    : 'Lý do từ chối...',
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isApprove ? AppColors.success : AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isApprove ? 'Xác nhận duyệt' : 'Xác nhận từ chối'),
          ),
        ],
      ),
    );

    final noteText = noteController.text.trim();
    noteController.dispose();

    if (confirmed == true) {
      final res = await LeaveRequestService().reviewLeaveRequest(
        requestId: requestId,
        decision: decision,
        teacherNote: noteText,
      );

      if (!mounted) return;
      if (res['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isApprove ? 'Đã duyệt đơn nghỉ phép!' : 'Đã từ chối đơn.',
            ),
            backgroundColor: isApprove ? AppColors.success : AppColors.error,
          ),
        );
        _loadPendingRequests();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res['message'] ?? 'Thao tác thất bại.'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cardBg = TeacherUiStyle.cardBg(context);
    final textMain = TeacherUiStyle.textMain(context);
    final textSub = TeacherUiStyle.textSub(context);

    final scaffold = Scaffold(
      appBar: AppBar(
        title: const Text('Duyệt đơn xin nghỉ phép'),
        backgroundColor: cardBg,
        foregroundColor: textMain,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Tải lại',
            onPressed: _loadPendingRequests,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadPendingRequests,
              child: _pendingList.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      children: const [
                        AppEmptyCard(
                          icon: Icons.check_circle_outline,
                          title: 'Đã xử lý hết',
                          message:
                              'Không có đơn xin nghỉ phép nào đang chờ duyệt!',
                        ),
                      ],
                    )
                  : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      itemCount: _pendingList.length,
                      itemBuilder: (context, index) {
                        final item = _pendingList[index];
                        final student = item['student'] ?? {};
                        final guardian = item['submittedByGuardian'] ?? {};
                        final studentName =
                            student['name']?.toString() ?? 'Học sinh';
                        final classLabel = student['className']?.toString();

                        return Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: cardBg,
                            border: Border.all(
                              color: TeacherUiStyle.cardBorder(context),
                              width: AppColors.cardBorderWidth,
                            ),
                            borderRadius: AppColors.cardBorderRadius,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      classLabel != null &&
                                              classLabel.isNotEmpty
                                          ? '$studentName · $classLabel'
                                          : studentName,
                                      style: TextStyle(
                                        fontSize: 16.5,
                                        fontWeight: FontWeight.bold,
                                        color: textMain,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.warning.withValues(
                                        alpha: 0.14,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: AppColors.warning.withValues(
                                          alpha: 0.4,
                                        ),
                                      ),
                                    ),
                                    child: const Text(
                                      'Chờ duyệt',
                                      style: TextStyle(
                                        color: AppColors.warning,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Thời gian: ${item['startDate']} → ${item['endDate']}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: textMain,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Lý do: ${item['reason']}',
                                style: TextStyle(color: textMain),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Phụ huynh: ${guardian['name'] ?? 'Chưa rõ'} (${guardian['phone'] ?? ''})',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: textSub,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppColors.error,
                                      side: const BorderSide(
                                        color: AppColors.error,
                                      ),
                                    ),
                                    onPressed: () => _showReviewDialog(
                                      item['id'] as int,
                                      studentName,
                                      'REJECTED',
                                    ),
                                    icon: const Icon(Icons.close, size: 18),
                                    label: const Text('Từ chối'),
                                  ),
                                  const SizedBox(width: 10),
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.success,
                                      foregroundColor: Colors.white,
                                    ),
                                    onPressed: () => _showReviewDialog(
                                      item['id'] as int,
                                      studentName,
                                      'APPROVED',
                                    ),
                                    icon: const Icon(Icons.check, size: 18),
                                    label: const Text('Duyệt'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
    );

    return TeacherUiStyle.wrapWebFrame(context, scaffold);
  }
}
