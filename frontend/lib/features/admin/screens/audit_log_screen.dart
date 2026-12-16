import 'package:ashadeep/core/services/audit_log_service.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/utils/constants.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

class AuditLogScreen extends StatefulWidget {
  final AuditLogService? auditLogService;

  const AuditLogScreen({super.key, this.auditLogService});

  @override
  State<AuditLogScreen> createState() => _AuditLogScreenState();
}

class _AuditLogScreenState extends State<AuditLogScreen> {
  late final AuditLogService _service;
  bool _isLoading = true;
  String? _error;
  String? _selectedAction;
  List<Map<String, dynamic>> _logs = [];

  static const Map<String, String> _actionFilters = {
    '': 'Tất cả',
    'ADMIN_RESET_PASSWORD': 'Cấp lại MK',
    'CHANGE_PASSWORD': 'Đổi MK',
    'UPDATE_TIMETABLE': 'Sửa TKB',
    'LINK_GUARDIAN': 'Gắn PH',
    'CREATE_TEACHING_ASSIGNMENT': 'Phân công',
  };

  @override
  void initState() {
    super.initState();
    _service = widget.auditLogService ?? AuditLogService();
    _loadLogs();
  }

  Future<void> _loadLogs() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final list = await _service.getAuditLogs(action: _selectedAction);
      if (!mounted) return;
      setState(() {
        _logs = list;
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

  String _formatDate(dynamic raw) {
    if (raw == null) return '';
    final parsed = DateTime.tryParse(raw.toString());
    if (parsed == null) return raw.toString();
    return DateFormat('HH:mm, dd/MM/yyyy').format(parsed);
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveWebFrame.wrap(context, _buildScreenContent(context));
  }

  Widget _buildScreenContent(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundOf(context),
      appBar: AppBar(
        title: const Text('Nhật ký kiểm toán hệ thống'),
        elevation: 0,
        actions: [
          IconButton(
            key: const ValueKey('btn_refresh_audit_logs'),
            tooltip: 'Làm mới',
            icon: const Icon(Icons.refresh),
            onPressed: _loadLogs,
          ),
        ],
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: _actionFilters.entries.map((entry) {
                final isSelected = (_selectedAction ?? '') == entry.key;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    key: ValueKey('filter_audit_${entry.key}'),
                    label: Text(entry.value),
                    selected: isSelected,
                    onSelected: (_) {
                      setState(() {
                        _selectedAction =
                            entry.key.isEmpty ? null : entry.key;
                      });
                      _loadLogs();
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: _isLoading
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
                                onPressed: _loadLogs,
                                child: const Text('Thử lại'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : _logs.isEmpty
                        ? const Center(
                            child: Text('Chưa có nhật ký thao tác nào.'),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: _logs.length,
                            itemBuilder: (context, index) {
                              final log = _logs[index];
                              final actor =
                                  log['actorUsername']?.toString() ?? 'SYSTEM';
                              final isSystem = actor == 'SYSTEM';
                              final action = log['action']?.toString() ?? '';
                              final details = log['details']?.toString() ?? '';

                              return Card(
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                margin: const EdgeInsets.only(bottom: 12),
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      SizedBox(
                                        width: double.infinity,
                                        child: Wrap(
                                          alignment:
                                              WrapAlignment.spaceBetween,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          spacing: 8,
                                          runSpacing: 6,
                                          children: [
                                            Text(
                                              action,
                                              style: AppTextStyles.heading2(
                                                context,
                                              ).copyWith(fontSize: 15),
                                            ),
                                            Chip(
                                              label: Text(
                                                log['actorRole']?.toString() ??
                                                    'SYSTEM',
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  color: Colors.white,
                                                ),
                                              ),
                                              backgroundColor: isSystem
                                                  ? AppColors.warning
                                                  : AppColors.primaryOf(
                                                      context,
                                                    ),
                                              padding: EdgeInsets.zero,
                                              visualDensity:
                                                  VisualDensity.compact,
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (details.isNotEmpty) ...[
                                        const SizedBox(height: 6),
                                        Text(
                                          details,
                                          style: AppTextStyles.body(context),
                                        ),
                                      ],
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.person_outline,
                                            size: 14,
                                            color: AppColors.textTertiaryOf(
                                              context,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Expanded(
                                            child: Text(
                                              '$actor • ${_formatDate(log['createdAt'])}',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: AppColors.textTertiaryOf(
                                                  context,
                                                ),
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}
