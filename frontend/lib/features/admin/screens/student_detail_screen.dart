import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/utils/constants.dart';
import 'package:ashadeep/core/models/student.dart';
import 'package:ashadeep/core/models/fee.dart';
import 'package:ashadeep/features/admin/widgets/admin_account_action_card.dart';
import 'package:ashadeep/features/admin/widgets/student_guardian_card.dart';
import 'package:intl/intl.dart';

class StudentDetailScreen extends StatefulWidget {
  final Student student;

  const StudentDetailScreen({super.key, required this.student});

  @override
  State<StudentDetailScreen> createState() => _StudentDetailScreenState();
}

class _StudentDetailScreenState extends State<StudentDetailScreen> {
  bool _isAadhaarVisible = false;

  // Mock Fees Data
  final List<Fee> _fees = [];

  @override
  Widget build(BuildContext context) {
    return ResponsiveWebFrame.wrap(context, _buildScreenContent(context));
  }

  Widget _buildScreenContent(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundOf(context),
      appBar: AppBar(title: Text(widget.student.name)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildProfileCard(context),
            const SizedBox(height: 16),
            AdminAccountActionCard(
              userId: widget.student.userId,
              displayName: widget.student.name,
              username: widget.student.username ?? widget.student.admissionNumber,
              initialIsLocked: widget.student.isLocked,
            ),
            const SizedBox(height: 16),
            StudentGuardianCard(studentId: widget.student.id),
            const SizedBox(height: 24),
            Text('Fee Management', style: AppTextStyles.heading2(context)),
            const SizedBox(height: 12),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _fees.length,
              itemBuilder: (context, index) {
                final fee = _fees[index];
                // Hide Board Fees if not Class 10 or 12
                if (fee.feeType == 'Board Fees' &&
                    !['10', '12'].contains(widget.student.className)) {
                  return const SizedBox.shrink();
                }
                return _buildFeeItem(context, fee);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 40,
                backgroundColor: AppColors.primaryOf(
                  context,
                ).withValues(alpha: 0.1),
                backgroundImage: widget.student.photoUrl.startsWith('http')
                    ? NetworkImage(widget.student.photoUrl)
                    : AssetImage(widget.student.photoUrl) as ImageProvider,
                onBackgroundImageError: (_, _) =>
                    const Icon(Icons.person, size: 40),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.student.name,
                      style: AppTextStyles.heading2(context),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Class: ${widget.student.className} | Admn No: ${widget.student.admissionNumber}',
                      style: AppTextStyles.body(context),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Gender: ${widget.student.gender}',
                      style: AppTextStyles.body(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 30),
          _buildInfoRow(context, 'Father\'s Name', widget.student.fatherName),
          const SizedBox(height: 10),
          _buildInfoRow(context, 'Mother\'s Name', widget.student.motherName),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Aadhaar No:',
                style: AppTextStyles.body(
                  context,
                ).copyWith(fontWeight: FontWeight.bold),
              ),
              Row(
                children: [
                  Text(
                    _isAadhaarVisible
                        ? widget.student.aadhaar
                        : widget.student.aadhaar.length >= 9
                        ? widget.student.aadhaar.replaceRange(
                            0,
                            9,
                            'XXXX-XXXX-',
                          )
                        : widget.student.aadhaar.isNotEmpty
                        ? 'XXXX'
                        : 'N/A',
                    style: AppTextStyles.body(context),
                  ),
                  IconButton(
                    icon: Icon(
                      _isAadhaarVisible
                          ? Icons.visibility_off
                          : Icons.visibility,
                      color: AppColors.primaryOf(context),
                    ),
                    onPressed: () {
                      setState(() {
                        _isAadhaarVisible = !_isAadhaarVisible;
                      });
                    },
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(BuildContext context, String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          '$label:',
          style: AppTextStyles.body(
            context,
          ).copyWith(fontWeight: FontWeight.bold),
        ),
        Text(value, style: AppTextStyles.body(context)),
      ],
    );
  }

  Widget _buildFeeItem(BuildContext context, Fee fee) {
    Color statusColor;
    IconData statusIcon;

    switch (fee.status) {
      case 'Paid':
        statusColor = AppColors.success;
        statusIcon = Icons.check_circle;
        break;
      case 'Late':
        statusColor = Colors.orange;
        statusIcon = Icons.warning;
        break;
      default:
        statusColor = AppColors.error;
        statusIcon = Icons.pending;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ExpansionTile(
        leading: CircleAvatar(
          backgroundColor: statusColor.withValues(alpha: 0.1),
          child: Icon(statusIcon, color: statusColor),
        ),
        title: Text(
          fee.feeType,
          style: AppTextStyles.heading2(context).copyWith(fontSize: 16),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'DueDate: ${DateFormat('dd MMM yyyy').format(fee.dueDate)}',
              style: TextStyle(color: statusColor, fontWeight: FontWeight.bold),
            ),
            InkWell(
              onTap: () {
                showModalBottomSheet(
                  context: context,
                  builder: (context) => _buildFeeHistory(context, fee.feeType),
                );
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4.0),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.history,
                      size: 14,
                      color: AppColors.primaryOf(context),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'View History',
                      style: TextStyle(
                        color: AppColors.primaryOf(context),
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        trailing: Text(
          '${fee.amount.toStringAsFixed(0)}đ',
          style: AppTextStyles.heading2(context).copyWith(fontSize: 16),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (fee.status == 'Paid')
                  Text(
                    'Đã đóng ngày: ${DateFormat('dd/MM/yyyy').format(fee.paymentDate!)}',
                    style: TextStyle(color: AppColors.success),
                  ),
                if (fee.remarks != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8.0),
                    child: Text(
                      fee.remarks!,
                      style: TextStyle(
                        fontStyle: FontStyle.italic,
                        color: AppColors.textTertiaryOf(context),
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (fee.status != 'Paid')
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.notifications_active),
                          label: const Text('Gửi nhắc nhở'),
                          onPressed: () {
                            _showSmsSimulationDialog(
                              context,
                              "Kính gửi Phụ huynh, khoản ${fee.feeType} của em ${widget.student.name} hiện chưa thanh toán. Vui lòng hoàn tất ${fee.amount.toStringAsFixed(0)}đ trước ngày ${DateFormat('dd/MM/yyyy').format(fee.dueDate)}.",
                              "Đã gửi nhắc nhở",
                            );
                          },
                        ),
                      ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryOf(context),
                        ),
                        icon: const Icon(Icons.edit, color: Colors.white),
                        label: const Text(
                          'Cập nhật trạng thái',
                          style: TextStyle(color: Colors.white),
                        ),
                        onPressed: () {
                          // Show Edit Dialog
                          _showEditStatusDialog(context, fee);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showSmsSimulationDialog(
    BuildContext context,
    String message,
    String title,
  ) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.sms, color: AppColors.secondary),
              const SizedBox(width: 10),
              Text(title),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Mô phỏng SMS gửi tới số điện thoại đã đăng ký:",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.borderOf(context)),
                ),
                child: Text(
                  message,
                  style: AppTextStyles.body(context).copyWith(fontSize: 14),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Đóng'),
            ),
          ],
        );
      },
    );
  }

  void _showEditStatusDialog(BuildContext context, Fee fee) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('Cập nhật trạng thái ${fee.feeType}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: const Text('Đánh dấu đã đóng'),
                subtitle: const Text('Sẽ gửi tin nhắn xác nhận thanh toán'),
                leading: const Icon(
                  Icons.check_circle,
                  color: AppColors.success,
                ),
                onTap: () {
                  setState(() {
                    fee.status = 'Paid';
                    fee.paymentDate = DateTime.now();
                    fee.remarks =
                        'Quản trị viên cập nhật ngày ${DateFormat('dd/MM/yyyy').format(DateTime.now())}';
                  });
                  Navigator.pop(context);
                  _showSmsSimulationDialog(
                    context,
                    "Kính gửi Phụ huynh, nhà trường đã nhận ${fee.amount}đ khoản ${fee.feeType} của em ${widget.student.name}. Trân trọng.",
                    "Xác nhận thanh toán",
                  );
                },
              ),
              ListTile(
                title: const Text('Đánh dấu quá hạn & áp dụng phụ phí'),
                subtitle: const Text('Cộng thêm phụ phí 50.000đ'),
                leading: const Icon(Icons.warning, color: AppColors.warning),
                onTap: () {
                  setState(() {
                    fee.status = 'Late';
                    fee.remarks =
                        'Phụ phí quá hạn (+50.000đ) ngày ${DateFormat('dd/MM/yyyy').format(DateTime.now())}';
                  });
                  Navigator.pop(context);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFeeHistory(BuildContext context, String feeType) {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Lịch sử $feeType', style: AppTextStyles.heading2(context)),
          const SizedBox(height: 16),
          ListTile(
            leading: const Icon(Icons.check_circle, color: AppColors.success),
            title: const Text('Đã đóng - Tháng 01/2026'),
            subtitle: const Text('Chuyển khoản • 10/01/2026'),
            trailing: const Text(
              '1.500.000đ',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.check_circle, color: AppColors.success),
            title: const Text('Đã đóng - Tháng 12/2025'),
            subtitle: const Text('Tiền mặt • 05/12/2025'),
            trailing: const Text(
              '1.500.000đ',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.warning, color: AppColors.warning),
            title: const Text('Đóng muộn - Tháng 11/2025'),
            subtitle: const Text('Đã đóng kèm phụ phí • 20/11/2025'),
            trailing: const Text(
              '1.550.000đ',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
