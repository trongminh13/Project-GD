import 'package:ashadeep/core/services/academic_service.dart';
import 'package:ashadeep/utils/constants.dart';
import 'package:material_ui/material_ui.dart';

class StudentGuardianCard extends StatefulWidget {
  final String studentId;
  final AcademicService? academicService;

  const StudentGuardianCard({
    super.key,
    required this.studentId,
    this.academicService,
  });

  @override
  State<StudentGuardianCard> createState() => _StudentGuardianCardState();
}

class _StudentGuardianCardState extends State<StudentGuardianCard> {
  late final AcademicService _service;
  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _guardians = [];

  @override
  void initState() {
    super.initState();
    _service = widget.academicService ?? AcademicService();
    _loadGuardians();
  }

  Future<void> _loadGuardians() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final list = await _service.getStudentGuardians(widget.studentId);
      if (!mounted) return;
      setState(() {
        _guardians = list;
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

  Future<void> _showLinkGuardianDialog() async {
    final phoneCtrl = TextEditingController();
    String relationship = 'FATHER';
    bool isPrimary = _guardians.isEmpty;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          title: const Text('Gắn phụ huynh cho học sinh'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  key: const ValueKey('input_guardian_phone'),
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Số điện thoại phụ huynh',
                    hintText: 'VD: 0912000101',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: relationship,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Quan hệ'),
                  items: const [
                    DropdownMenuItem(value: 'FATHER', child: Text('Bố')),
                    DropdownMenuItem(value: 'MOTHER', child: Text('Mẹ')),
                    DropdownMenuItem(
                      value: 'GUARDIAN',
                      child: Text('Người giám hộ'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => relationship = v);
                  },
                ),
                Row(
                  children: [
                    Checkbox(
                      value: isPrimary,
                      onChanged: (v) =>
                          setDialogState(() => isPrimary = v ?? false),
                    ),
                    const Expanded(
                      child: Text('Phụ huynh liên hệ chính'),
                    ),
                  ],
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
              key: const ValueKey('btn_confirm_link_guardian'),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Gắn liên kết'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && phoneCtrl.text.trim().isNotEmpty) {
      try {
        await _service.linkGuardianToStudent(
          widget.studentId,
          guardianPhone: phoneCtrl.text.trim(),
          relationship: relationship,
          isPrimary: isPrimary,
        );
        await _loadGuardians();
        _showSnack('Đã gắn liên kết phụ huynh.');
      } catch (e) {
        _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
      }
    }
  }

  Future<void> _confirmUnlink(Map<String, dynamic> g) async {
    final guardianId = g['guardianId'] as int;
    final name = g['fullName']?.toString() ?? 'phụ huynh này';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        title: const Text('Gỡ liên kết phụ huynh?'),
        content: Text('Bạn có chắc muốn gỡ $name khỏi học sinh này?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Gỡ liên kết'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _service.unlinkGuardianFromStudent(widget.studentId, guardianId);
        await _loadGuardians();
        _showSnack('Đã gỡ liên kết phụ huynh.');
      } catch (e) {
        _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
      }
    }
  }

  String _relationshipLabel(String? rel) {
    switch (rel) {
      case 'FATHER':
        return 'Bố';
      case 'MOTHER':
        return 'Mẹ';
      default:
        return 'Người giám hộ';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).dividerColor.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Text(
                'Phụ huynh liên kết',
                style: AppTextStyles.heading2(context),
              ),
              OutlinedButton.icon(
                key: const ValueKey('btn_link_guardian'),
                onPressed: _showLinkGuardianDialog,
                icon: const Icon(Icons.person_add_alt_1, size: 18),
                label: const Text('Gắn phụ huynh'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_isLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_error != null)
            Text(_error!, style: TextStyle(color: AppColors.error))
          else if (_guardians.isEmpty)
            const Text('Chưa có phụ huynh nào được liên kết.')
          else
            ..._guardians.map((g) {
              final guardianId = g['guardianId'] as int;
              final isPrimary = g['isPrimary'] == true;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    const CircleAvatar(child: Icon(Icons.family_restroom)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                '${g['fullName'] ?? ''}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (isPrimary)
                                Chip(
                                  label: const Text(
                                    'Chính',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.white,
                                    ),
                                  ),
                                  backgroundColor:
                                      AppColors.primaryOf(context),
                                  padding: EdgeInsets.zero,
                                  visualDensity: VisualDensity.compact,
                                ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${_relationshipLabel(g['relationship']?.toString())} • ${g['phone'] ?? ''}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      key: ValueKey('unlink_guardian_$guardianId'),
                      tooltip: 'Gỡ liên kết',
                      icon: Icon(Icons.link_off, color: AppColors.error),
                      onPressed: () => _confirmUnlink(g),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
