import 'package:ashadeep/core/network/api_client.dart';
import 'package:ashadeep/core/network/api_timeout_policy.dart';
import 'package:ashadeep/core/services/auth_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/utils/constants.dart';

class SendNoticesScreen extends StatefulWidget {
  final ApiClient? apiClient;
  final AuthService? authService;

  const SendNoticesScreen({super.key, this.apiClient, this.authService});

  @override
  State<SendNoticesScreen> createState() => _SendNoticesScreenState();
}

class _SendNoticesScreenState extends State<SendNoticesScreen> {
  final _titleController = TextEditingController();
  final _messageController = TextEditingController();
  final _eventDateController = TextEditingController();
  final _locationController = TextEditingController();
  bool _isSending = false;
  String _selectedType = 'ANNOUNCEMENT';
  String _selectedAudience = 'Toàn trường';
  final List<String> _audiences = [
    'Toàn trường',
    'Khối 1',
    'Khối 2',
    'Khối 3',
    'Khối 4',
    'Khối 5',
  ];

  @override
  void dispose() {
    _titleController.dispose();
    _messageController.dispose();
    _eventDateController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _submitNotice() async {
    final title = _titleController.text.trim();
    final body = _messageController.text.trim();
    if (title.isEmpty || body.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng nhập đầy đủ tiêu đề và nội dung'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _isSending = true);
    try {
      if ((widget.authService ?? AuthService()).isDemoMode) {
        await Future.delayed(const Duration(milliseconds: 300));
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Đã gửi thông báo (Demo) tới $_selectedAudience!'),
            backgroundColor: AppColors.success,
          ),
        );
        Navigator.pop(context, true);
        return;
      }

      String audienceType = 'ALL';
      String? targetId;
      if (_selectedAudience.startsWith('Khối ')) {
        audienceType = 'GRADE';
        targetId = _selectedAudience.replaceFirst('Khối ', '').trim();
      }

      await (widget.apiClient ?? ApiClient.instance).post(
        '/notifications/send',
        body: {
          'title': title,
          'body': body,
          'audienceType': audienceType,
          'targetId': ?targetId,
          'notificationType': _selectedType,
          if (_selectedType == 'EVENT' &&
              _eventDateController.text.trim().isNotEmpty)
            'eventDate': _eventDateController.text.trim(),
          if (_selectedType == 'EVENT' &&
              _locationController.text.trim().isNotEmpty)
            'location': _locationController.text.trim(),
        },
        policy: ApiTimeoutPolicy.mutation,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Đã phát thông báo tới $_selectedAudience!'),
          backgroundColor: AppColors.success,
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Không thể phát thông báo: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveWebFrame.wrap(context, _buildScreenContent(context));
  }

  Widget _buildScreenContent(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundOf(context),
      appBar: AppBar(title: const Text('Gửi thông báo'), elevation: 0),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Soạn thông báo mới',
                        style: AppTextStyles.heading2(context),
                      ),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surface,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Loại thông báo',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                ChoiceChip(
                                  key: const ValueKey('chip_type_announcement'),
                                  label: const Text('Thông báo chung'),
                                  selected: _selectedType == 'ANNOUNCEMENT',
                                  onSelected: (_) => setState(
                                    () => _selectedType = 'ANNOUNCEMENT',
                                  ),
                                ),
                                ChoiceChip(
                                  key: const ValueKey('chip_type_event'),
                                  label: const Text('Sự kiện'),
                                  selected: _selectedType == 'EVENT',
                                  onSelected: (_) =>
                                      setState(() => _selectedType = 'EVENT'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'Đối tượng nhận',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 8),
                            DropdownButtonFormField<String>(
                              key: const ValueKey('send_notice_audience_dropdown'),
                              initialValue: _selectedAudience,
                              decoration: InputDecoration(
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                              ),
                              items: _audiences.map((String value) {
                                return DropdownMenuItem<String>(
                                  value: value,
                                  child: Text(value),
                                );
                              }).toList(),
                              onChanged: (newValue) {
                                setState(() {
                                  _selectedAudience = newValue!;
                                });
                              },
                            ),
                            const SizedBox(height: 16),
                            if (_selectedType == 'EVENT') ...[
                              TextField(
                                key: const ValueKey('input_event_date'),
                                controller: _eventDateController,
                                decoration: InputDecoration(
                                  labelText: 'Ngày giờ sự kiện',
                                  hintText: 'VD: 20/12/2026 08:00',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                key: const ValueKey('input_event_location'),
                                controller: _locationController,
                                decoration: InputDecoration(
                                  labelText: 'Địa điểm',
                                  hintText: 'VD: Hội trường A',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                            const Text(
                              'Tiêu đề',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _titleController,
                              decoration: InputDecoration(
                                hintText:
                                    'Ví dụ: Thông báo lịch nghỉ lễ toàn trường',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'Nội dung thông báo',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _messageController,
                              maxLines: 5,
                              decoration: InputDecoration(
                                hintText: 'Nhập nội dung thông báo...',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.warning,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _isSending ? null : _submitNotice,
                      icon: _isSending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.send, color: Colors.white),
                      label: Text(
                        _isSending ? 'Đang gửi...' : 'Phát thông báo',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
