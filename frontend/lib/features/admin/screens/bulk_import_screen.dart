import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:ashadeep/utils/constants.dart';
import 'package:ashadeep/core/services/auth_service.dart';

class BulkImportScreen extends StatefulWidget {
  final Future<PlatformFile?> Function()? onPickFile;
  final http.Client? httpClient;
  final AuthService? authService;

  const BulkImportScreen({
    super.key,
    this.onPickFile,
    this.httpClient,
    this.authService,
  });

  @override
  State<BulkImportScreen> createState() => _BulkImportScreenState();
}

class _BulkImportScreenState extends State<BulkImportScreen> {
  bool _isLoading = false;
  bool _isSuccess = false;
  String? _statusMessage;
  List<Map<String, dynamic>> _rowErrors = [];

  Future<void> _pickAndUploadFile() async {
    try {
      PlatformFile? pickedFile;
      if (widget.onPickFile != null) {
        pickedFile = await widget.onPickFile!();
      } else {
        FilePickerResult? result = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['xlsx', 'xls'],
          withData: true,
        );
        if (result != null && result.files.isNotEmpty) {
          pickedFile = result.files.single;
        }
      }

      if (pickedFile != null) {
        final fileName = pickedFile.name;
        final bytes = pickedFile.bytes;
        final filePath = kIsWeb ? null : pickedFile.path;

        if (bytes == null && filePath == null) {
          setState(() {
            _isSuccess = false;
            _rowErrors = [];
            _statusMessage = 'Không thể đọc dữ liệu file đã chọn.';
          });
          return;
        }

        setState(() {
          _isLoading = true;
          _isSuccess = false;
          _rowErrors = [];
          _statusMessage = "Đang tải tệp lên, vui lòng đợi...";
        });

        final authService = widget.authService ?? AuthService();
        if (authService.isDemoMode) {
          await Future.delayed(const Duration(milliseconds: 500));
          if (!mounted) return;
          setState(() {
            _isSuccess = true;
            _rowErrors = [];
            _statusMessage =
                'Chế độ Demo: Đã kiểm tra và nhập thành công tệp $fileName (không ghi dữ liệu dở dang).';
          });
          return;
        }

        final token = await authService.getToken();

        var request = http.MultipartRequest(
          'POST',
          Uri.parse('${ApiConstants.baseUrl}/upload/students'),
        );

        request.headers.addAll({'Authorization': 'Bearer $token'});

        if (bytes != null) {
          request.files.add(
            http.MultipartFile.fromBytes(
              'file',
              bytes,
              filename: fileName,
            ),
          );
        } else {
          request.files.add(
            await http.MultipartFile.fromPath('file', filePath!),
          );
        }

        var streamedResponse = widget.httpClient != null
            ? await widget.httpClient!.send(request)
            : await request.send();
        var response = await http.Response.fromStream(streamedResponse);

        Map<String, dynamic> bodyJson = {};
        if (response.body.isNotEmpty) {
          try {
            final parsed = jsonDecode(response.body);
            if (parsed is Map<String, dynamic>) {
              bodyJson = parsed;
            }
          } catch (_) {}
        }

        if (response.statusCode == 200) {
          setState(() {
            _isSuccess = true;
            _rowErrors = [];
            _statusMessage =
                bodyJson['message']?.toString() ?? 'Nhập danh sách thành công!';
          });
        } else {
          final rawErrors = bodyJson['errors'];
          final parsedErrors = rawErrors is List
              ? rawErrors.whereType<Map<String, dynamic>>().toList()
              : <Map<String, dynamic>>[];
          setState(() {
            _isSuccess = false;
            _rowErrors = parsedErrors;
            _statusMessage =
                bodyJson['message']?.toString() ??
                'Thất bại (${response.statusCode}): ${response.body}';
          });
        }
      }
    } catch (e) {
      setState(() {
        _isSuccess = false;
        _rowErrors = [];
        _statusMessage = 'Đã xảy ra lỗi: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveWebFrame.wrap(context, _buildScreenContent(context));
  }

  Widget _buildScreenContent(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nhập dữ liệu Excel hàng loạt')),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(
              Icons.table_view,
              size: 80,
              color: AppColors.primaryOf(context),
            ),
            const SizedBox(height: 24),
            Text(
              'Tải lên file Excel danh sách học sinh (.xlsx) để đồng bộ vào cơ sở dữ liệu.',
              textAlign: TextAlign.center,
              style: AppTextStyles.body(context).copyWith(fontSize: 16),
            ),
            const SizedBox(height: 40),
            if (_isLoading)
              const Center(child: CircularProgressIndicator())
            else
              ElevatedButton.icon(
                onPressed: _pickAndUploadFile,
                icon: const Icon(Icons.upload_file),
                label: const Text('Chọn file Excel (.xlsx)'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryOf(context),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  textStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            const SizedBox(height: 32),
            if (_statusMessage != null)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _isSuccess
                      ? AppColors.success.withValues(alpha: 0.1)
                      : AppColors.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _isSuccess ? AppColors.success : AppColors.error,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _statusMessage!,
                      style: TextStyle(
                        color: _isSuccess ? AppColors.success : AppColors.error,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (_rowErrors.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 220),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: _rowErrors.length,
                          separatorBuilder: (_, _) => const Divider(height: 10),
                          itemBuilder: (context, index) {
                            final err = _rowErrors[index];
                            final sheet = err['sheetName'] ?? 'Sheet1';
                            final row = err['rowNumber'] ?? '?';
                            final col = err['field'] ?? '';
                            final msg = err['message'] ?? '';
                            return Text(
                              '• [$sheet - Dòng $row] ($col): $msg',
                              style: const TextStyle(
                                color: AppColors.error,
                                fontSize: 13,
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
