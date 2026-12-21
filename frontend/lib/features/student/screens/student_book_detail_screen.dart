import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/theme/theme_manager.dart';
import 'package:ashadeep/core/widgets/app_shell.dart' show AppThemedBackdrop;
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/features/student/screens/student_book_reader_screen.dart';

class StudentBookDetailScreen extends StatefulWidget {
  final Map<String, dynamic> data;
  final bool? demoMode;

  const StudentBookDetailScreen({super.key, required this.data, this.demoMode});

  @override
  State<StudentBookDetailScreen> createState() =>
      _StudentBookDetailScreenState();
}

class _StudentBookDetailScreenState extends State<StudentBookDetailScreen> {
  late bool _isDownloaded;
  bool _isDownloading = false;
  double _downloadProgress = 0.0;
  Timer? _downloadTimer;
  late int _lastReadPage;

  List<Map<String, dynamic>> get _tableOfContents {
    final rawChapters =
        widget.data['chapters'] ?? widget.data['tableOfContents'];
    if (rawChapters is List && rawChapters.isNotEmpty) {
      final totalPages = _resolveTotalPages();
      final parsed = <Map<String, dynamic>>[];
      for (final item in rawChapters) {
        if (item is Map) {
          final chapterTitle = item['title']?.toString().trim() ?? '';
          final startPage = int.tryParse(item['startPage']?.toString() ?? '');
          if (chapterTitle.isNotEmpty && startPage != null && startPage > 0) {
            parsed.add({
              'title': chapterTitle,
              'startPage': startPage.clamp(1, totalPages),
            });
          }
        }
      }
      if (parsed.isNotEmpty) return parsed;
    }

    if (!FeatureFlags.useDemoFallback) {
      return const [];
    }

    final title = (widget.data['title'] ?? '').toString().toLowerCase();
    if (title.contains('toán 1') || title.contains('toan 1')) {
      return [
        {
          'title': 'Chủ đề 1: Làm quen với một số hình (Trang 4 - 23)',
          'startPage': 4,
        },
        {
          'title':
              'Chủ đề 2: Làm quen với chữ số và phép so sánh (Trang 24 - 49)',
          'startPage': 24,
        },
        {
          'title': 'Chủ đề 3: Phép cộng và phép trừ trong phạm vi 10 (Trang 50 - 81)',
          'startPage': 50,
        },
        {
          'title':
              'Chủ đề 4: Làm quen với hình khối và thời gian (Trang 82 - 99)',
          'startPage': 82,
        },
        {
          'title': 'Chủ đề 5: Ôn tập học kì 1 và ứng dụng thực hành (Trang 100 - 118)',
          'startPage': 100,
        },
      ];
    }
    return const [];
  }

  int _resolveTotalPages() {
    final parsed = int.tryParse(widget.data['pageCount']?.toString() ?? '');
    return (parsed != null && parsed > 0) ? parsed : 110;
  }

  @override
  void initState() {
    super.initState();
    _isDownloaded = widget.data['isDownloaded'] ?? true;
    final totalPages = _resolveTotalPages();
    final rawLast = int.tryParse(widget.data['lastReadPage']?.toString() ?? '');
    _lastReadPage = (rawLast != null && rawLast > 0)
        ? rawLast.clamp(1, totalPages)
        : 1;
  }

  @override
  void dispose() {
    _downloadTimer?.cancel();
    super.dispose();
  }

  void _startDownload() {
    setState(() {
      _isDownloading = true;
      _downloadProgress = 0.05;
    });

    _downloadTimer?.cancel();
    _downloadTimer = Timer.periodic(const Duration(milliseconds: 250), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _downloadProgress += 0.2;
        if (_downloadProgress >= 1.0) {
          _downloadProgress = 1.0;
          _isDownloading = false;
          _isDownloaded = true;
          timer.cancel();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Đã tải xong sách: ${widget.data['title'] ?? 'Sách học'}! Sẵn sàng đọc offline.',
              ),
              backgroundColor: AppColors.success,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      });
    });
  }

  void _cancelDownload() {
    _downloadTimer?.cancel();
    setState(() {
      _isDownloading = false;
      _downloadProgress = 0.0;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Đã hủy tải sách.'),
        duration: Duration(seconds: 1),
      ),
    );
  }

  void _confirmDeleteDownload(String fileSize) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
        title: const Row(
          children: [
            Icon(Icons.delete_outline, color: AppColors.error),
            SizedBox(width: 8),
            Text(
              'Giải phóng bộ nhớ?',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Text(
          'Bạn có muốn xóa bản tải ngoại tuyến của cuốn sách này để giải phóng $fileSize dung lượng bộ nhớ? Bạn có thể tải lại bất kỳ lúc nào khi có kết nối mạng.',
          style: const TextStyle(
            fontSize: 14,
            color: AppColors.textMain,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Giữ lại',
              style: TextStyle(color: AppColors.textSub),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.zero,
              ),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              setState(() {
                _isDownloaded = false;
                _downloadProgress = 0.0;
              });
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Đã xóa bản tải và giải phóng $fileSize bộ nhớ thiết bị!',
                  ),
                  backgroundColor: AppColors.primary,
                  duration: const Duration(seconds: 2),
                ),
              );
            },
            child: const Text('Xác nhận xóa'),
          ),
        ],
      ),
    );
  }

  void _openReader({int? page}) async {
    final targetPage = page ?? _lastReadPage;
    final returnedPage = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) => StudentBookReaderScreen(
          data: widget.data,
          initialPage: targetPage,
          demoMode: widget.demoMode,
        ),
      ),
    );

    if (returnedPage != null && mounted) {
      setState(() {
        _lastReadPage = returnedPage;
      });
    }
  }

  String _resolveBackdropPath(BuildContext context) {
    try {
      return Provider.of<ThemeManager>(context).bgImagePath;
    } catch (_) {
      return ThemeManager.paperBackdropKey;
    }
  }

  Widget _wrapWithThemedBackdrop({
    required BuildContext context,
    required Widget child,
    double lightOverlayAlpha = 0.14,
    double darkOverlayAlpha = 0.70,
  }) {
    final bgImagePath = _resolveBackdropPath(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          key: const ValueKey('book_detail_themed_backdrop'),
          child: AppThemedBackdrop(
            bgImagePath: bgImagePath,
            blur: true,
            lightOverlayAlpha: lightOverlayAlpha,
            darkOverlayAlpha: darkOverlayAlpha,
          ),
        ),
        child,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveWebFrame.isDesktop(context);
    final theme = Theme.of(context);
    final title = widget.data['title'] ?? 'Sách học điện tử';
    final subject = widget.data['subjectName'] ?? 'Toán';
    final teacher = widget.data['teacherName'] ?? 'Cô Lê Thu Hà';
    final fileType = (widget.data['fileType'] ?? 'PDF')
        .toString()
        .toUpperCase();
    final fileSize = widget.data['fileSize'] ?? '4.8 MB';
    final safeFileName = title
        .toString()
        .replaceAll(RegExp(r'[^\w\s\.-]'), '')
        .replaceAll(' ', '_');
    final filePath =
        widget.data['filePath']?.toString() ??
        'file:///storage/emulated/0/Download/$safeFileName.pdf';
    final date = widget.data['createdAt'] != null
        ? widget.data['createdAt'].toString().split('T')[0]
        : '12/10/2026';
    final description =
        widget.data['description']?.toString() ??
        'Sách giáo khoa và tài liệu học tập điện tử phục vụ chương trình học. Học sinh có thể tra cứu mục lục, làm bài tập và đọc trực tiếp ngay trên hệ thống.';

    if (isDesktop) {
      return _buildDesktopScaffold(
        context: context,
        theme: theme,
        title: title.toString(),
        subject: subject.toString(),
        teacher: teacher.toString(),
        fileType: fileType,
        fileSize: fileSize.toString(),
        date: date,
        description: description,
      );
    }

    final scaffold = Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textMain),
          onPressed: () => Navigator.of(context).pop(),
          tooltip: 'Quay lại',
        ),
        title: const Text(
          'Chi tiết sách đọc',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppColors.textMain,
          ),
        ),
        actions: [
          if (_isDownloaded)
            IconButton(
              icon: const Icon(
                Icons.delete_outline,
                color: AppColors.textSub,
                size: 22,
              ),
              tooltip: 'Giải phóng bộ nhớ',
              onPressed: () => _confirmDeleteDownload(fileSize),
            ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1.0),
          child: Divider(height: 1, thickness: 1, color: AppColors.border),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Thẻ thông tin tổng quan bìa sách
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.border),
              color: AppColors.cardBg,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 64,
                  height: 80,
                  child: const Center(
                    child: Icon(
                      Icons.menu_book_rounded,
                      color: AppColors.primary,
                      size: 48,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.1),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Text(
                          subject,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textMain,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Giáo viên: $teacher',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSub,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Định dạng: $fileType ($fileSize) · $date',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSub,
                        ),
                      ),
                      if (_isDownloaded) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(
                              Icons.auto_stories,
                              size: 14,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                'Tiến độ: Đang đọc trang $_lastReadPage / ${_resolveTotalPages()}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Mô tả sách
          const Text(
            'Giới thiệu nội dung',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: AppColors.textMain,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.border),
              color: Colors.white,
            ),
            child: Text(
              description,
              style: const TextStyle(
                fontSize: 14,
                height: 1.5,
                color: AppColors.textMain,
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Mục lục bài học (chỉ hiện khi có dữ liệu thật hoặc demo Toán 1)
          if (_tableOfContents.isNotEmpty) ...[
            const Text(
              'Mục lục bài học',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: AppColors.textMain,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.border),
                color: Colors.white,
              ),
              child: Column(
                children: _tableOfContents.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final chapter = entry.value;
                  return InkWell(
                    onTap: () {
                      if (_isDownloaded) {
                        _openReader(page: chapter['startPage'] as int);
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Vui lòng tải sách về máy để mở đọc chương này!',
                            ),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        border: idx < _tableOfContents.length - 1
                            ? const Border(
                                bottom: BorderSide(color: AppColors.border),
                              )
                            : null,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.bookmark_outline,
                            size: 16,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              chapter['title'] as String,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textMain,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right,
                            size: 16,
                            color: AppColors.textSub,
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 20),
          ],
          // KHỐI QUẢN LÝ TẢI THEO NHU CẦU & KIỂM SOÁT BỘ NHỚ
          if (_isDownloaded)
            // Trạng thái 1: ĐÃ TẢI VỀ MÁY (Sẵn sàng đọc offline & Quản lý bộ nhớ)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surfaceAlt,
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.folder_open_outlined,
                        size: 18,
                        color: AppColors.primary,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Đường dẫn tệp PDF trên thiết bị:',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textMain,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: SelectableText(
                            filePath,
                            style: const TextStyle(
                              fontSize: 11,
                              fontFamily: 'monospace',
                              color: AppColors.textMain,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: const Icon(
                            Icons.copy,
                            size: 18,
                            color: AppColors.primary,
                          ),
                          tooltip: 'Sao chép đường dẫn',
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: filePath));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Đã sao chép đường dẫn file PDF vào bộ nhớ tạm!',
                                ),
                                duration: Duration(seconds: 2),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Row(
                    children: [
                      Icon(
                        Icons.check_circle_outline,
                        size: 16,
                        color: AppColors.success,
                      ),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Đã lưu trong bộ nhớ máy · Sẵn sàng đọc offline',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.success,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Divider(
                    height: 1,
                    color: AppColors.border.withValues(alpha: 0.6),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Bộ nhớ: $fileSize',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSub,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => _confirmDeleteDownload(fileSize),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.delete_outline,
                              size: 15,
                              color: AppColors.error,
                            ),
                            SizedBox(width: 4),
                            Text(
                              'Giải phóng bộ nhớ',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.error,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            )
          else if (_isDownloading)
            // Trạng thái 2: ĐANG TẢI VỀ MÁY (Hiển thị tiến trình On-Demand Download)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surfaceAlt,
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Đang tải sách về máy...',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textMain,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _cancelDownload,
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(50, 30),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text(
                          'Hủy',
                          style: TextStyle(
                            color: AppColors.error,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.zero,
                    child: LinearProgressIndicator(
                      value: _downloadProgress,
                      minHeight: 6,
                      backgroundColor: AppColors.border,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Tiến độ: ${(_downloadProgress * 100).toInt()}%',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                      Text(
                        'Dung lượng tệp: $fileSize',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSub,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            )
          else
            // Trạng thái 3: CHƯA TẢI VỀ MÁY (Khuyến khích tải theo nhu cầu, tiết kiệm bộ nhớ)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surfaceAlt,
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.cloud_download_outlined,
                        size: 20,
                        color: AppColors.primary,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Sách chưa lưu trong bộ nhớ máy',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textMain,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Tài liệu được lưu trên máy chủ giáo dục. Hãy tải về khi có mạng để học và đọc ngoại tuyến không tiêu hao 4G.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSub,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 38,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        side: const BorderSide(color: AppColors.primary),
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.zero,
                        ),
                      ),
                      onPressed: _startDownload,
                      icon: const Icon(Icons.file_download_outlined, size: 18),
                      label: Text('Tải về máy ngay ($fileSize)'),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 20),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(16),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.border, width: 1.0)),
        ),
        child: SizedBox(
          width: double.infinity,
          height: 48,
          child: _isDownloaded
              ? ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.zero,
                    ),
                  ),
                  onPressed: () => _openReader(),
                  icon: const Icon(Icons.chrome_reader_mode_outlined, size: 20),
                  label: const Text(
                    'Đọc sách ngay',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                )
              : (_isDownloading
                    ? ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.grey[400],
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: const RoundedRectangleBorder(
                            borderRadius: BorderRadius.zero,
                          ),
                        ),
                        onPressed: null,
                        icon: const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        ),
                        label: Text(
                          'Đang tải... ${(_downloadProgress * 100).toInt()}%',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      )
                    : ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: const RoundedRectangleBorder(
                            borderRadius: BorderRadius.zero,
                          ),
                        ),
                        onPressed: _startDownload,
                        icon: const Icon(
                          Icons.file_download_outlined,
                          size: 20,
                        ),
                        label: Text(
                          'Tải sách để đọc ($fileSize)',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      )),
        ),
      ),
    );

    return ResponsiveWebFrame.wrap(
      context,
      ClipRect(
        child: _wrapWithThemedBackdrop(
          context: context,
          child: scaffold,
          lightOverlayAlpha: 0.08,
          darkOverlayAlpha: 0.65,
        ),
      ),
    );
  }

  Widget _buildDesktopScaffold({
    required BuildContext context,
    required ThemeData theme,
    required String title,
    required String subject,
    required String teacher,
    required String fileType,
    required String fileSize,
    required String date,
    required String description,
  }) {
    final totalPages = _resolveTotalPages();
    final progressRatio = (_lastReadPage / totalPages).clamp(0.0, 1.0);
    final progressPercent = (progressRatio * 100).round();
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = theme.colorScheme.surface;
    final borderColor = isDark
        ? theme.colorScheme.outlineVariant
        : AppColors.border;
    final textMain = AppColors.textMainOf(context);
    final textSub = theme.colorScheme.onSurfaceVariant;
    final primary = theme.colorScheme.primary;

    final desktopScaffold = Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: isDark
            ? cardBg.withValues(alpha: 0.94)
            : Colors.white.withValues(alpha: 0.92),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        toolbarHeight: 58,
        automaticallyImplyLeading: false,
        titleSpacing: 16,
        title: Row(
          children: [
            TextButton.icon(
              onPressed: () => Navigator.of(context).pop(),
              style: TextButton.styleFrom(
                foregroundColor: textMain,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
              ),
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text(
                'Quay lại Tủ sách',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
            ),
            Container(
              width: 1,
              height: 18,
              margin: const EdgeInsets.symmetric(horizontal: 12),
              color: borderColor,
            ),
            Expanded(
              child: Text(
                'Chi tiết sách đọc',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: textMain,
                ),
              ),
            ),
          ],
        ),
        centerTitle: false,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Divider(height: 1, thickness: 1, color: borderColor),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        child: Center(
          child: ConstrainedBox(
            key: const ValueKey('book_detail_desktop_frame'),
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Cột trái: Bìa sách + Tiến độ + Nút đọc + Thông số tài liệu
                SizedBox(
                  width: 320,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: cardBg,
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Bìa sách lớn tỉ lệ dọc chuẩn SGK
                            AspectRatio(
                              aspectRatio: 3 / 3.8,
                              child: Container(
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      primary,
                                      primary.withValues(alpha: 0.82),
                                    ],
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          color: Colors.white.withValues(
                                            alpha: 0.18,
                                          ),
                                          child: Text(
                                            subject.toUpperCase(),
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 3,
                                          ),
                                          color: Colors.white.withValues(
                                            alpha: 0.18,
                                          ),
                                          child: Text(
                                            fileType,
                                            style: const TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const Spacer(),
                                    const Center(
                                      child: Icon(
                                        Icons.menu_book_rounded,
                                        color: Colors.white,
                                        size: 64,
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      title,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                        height: 1.3,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      '$totalPages trang · $fileSize',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.white.withValues(
                                          alpha: 0.85,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),

                            // Tiến độ đọc
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Text(
                                    'Tiến độ đọc',
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: textSub,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    'Trang $_lastReadPage / $totalPages ($progressPercent%)',
                                    textAlign: TextAlign.right,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            LinearProgressIndicator(
                              value: progressRatio,
                              minHeight: 6,
                              backgroundColor: borderColor.withValues(
                                alpha: 0.5,
                              ),
                              valueColor: AlwaysStoppedAnimation<Color>(
                                primary,
                              ),
                            ),
                            const SizedBox(height: 18),

                            // Nút CTA chính
                            SizedBox(
                              height: 44,
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: primary,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  shape: const RoundedRectangleBorder(
                                    borderRadius: BorderRadius.zero,
                                  ),
                                ),
                                onPressed: () => _openReader(),
                                icon: const Icon(
                                  Icons.chrome_reader_mode_outlined,
                                  size: 19,
                                ),
                                label: Text(
                                  _lastReadPage > 1
                                      ? 'Đọc tiếp trang $_lastReadPage'
                                      : 'Đọc sách ngay',
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Khối thông tin tài liệu (thay thế đường dẫn Android/4G)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: cardBg,
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Thông tin tài liệu',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: textMain,
                              ),
                            ),
                            const SizedBox(height: 12),
                            _buildDesktopMetaRow(
                              'Giáo viên chia sẻ',
                              teacher,
                              textMain,
                              textSub,
                            ),
                            const SizedBox(height: 8),
                            _buildDesktopMetaRow(
                              'Định dạng',
                              '$fileType ($fileSize)',
                              textMain,
                              textSub,
                            ),
                            const SizedBox(height: 8),
                            _buildDesktopMetaRow(
                              'Số trang',
                              '$totalPages trang',
                              textMain,
                              textSub,
                            ),
                            const SizedBox(height: 8),
                            _buildDesktopMetaRow(
                              'Ngày cập nhật',
                              date,
                              textMain,
                              textSub,
                            ),
                            const SizedBox(height: 12),
                            Divider(height: 1, color: borderColor),
                            const SizedBox(height: 10),
                            const Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.cloud_done_outlined,
                                  size: 16,
                                  color: AppColors.success,
                                ),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Đọc trực tuyến trên trình duyệt · Tự động lưu trang đọc',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.success,
                                      fontWeight: FontWeight.w600,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 24),

                // Cột phải: Tiêu đề + Giới thiệu + Mục lục bài học
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: cardBg,
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: primary.withValues(alpha: 0.1),
                                    border: Border.all(
                                      color: primary.withValues(alpha: 0.3),
                                    ),
                                  ),
                                  child: Text(
                                    subject,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: primary,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    border: Border.all(color: borderColor),
                                  ),
                                  child: Text(
                                    '$fileType · $totalPages trang',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: textSub,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Text(
                              title,
                              style: TextStyle(
                                fontSize: 23,
                                fontWeight: FontWeight.w700,
                                color: textMain,
                                height: 1.25,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Divider(height: 1, color: borderColor),
                            const SizedBox(height: 14),
                            Text(
                              'Giới thiệu nội dung',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: textMain,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              description,
                              style: TextStyle(
                                fontSize: 14,
                                height: 1.6,
                                color: textSub,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Khối Mục lục bài học (chỉ hiện khi có dữ liệu thật hoặc demo Toán 1)
                      if (_tableOfContents.isNotEmpty)
                        Container(
                          decoration: BoxDecoration(
                            color: cardBg,
                            border: Border.all(color: borderColor),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 14,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.toc_rounded,
                                      size: 19,
                                      color: primary,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Mục lục bài học (${_tableOfContents.length} phần)',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: textMain,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Divider(height: 1, color: borderColor),
                              ..._tableOfContents.asMap().entries.map((entry) {
                                final idx = entry.key;
                                final chapter = entry.value;
                                final startPage = chapter['startPage'] as int;
                                return Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: () => _openReader(page: startPage),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 20,
                                        vertical: 14,
                                      ),
                                      decoration: BoxDecoration(
                                        border:
                                            idx < _tableOfContents.length - 1
                                            ? Border(
                                                bottom: BorderSide(
                                                  color: borderColor,
                                                ),
                                              )
                                            : null,
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 26,
                                            height: 26,
                                            alignment: Alignment.center,
                                            decoration: BoxDecoration(
                                              color: primary.withValues(
                                                alpha: 0.1,
                                              ),
                                            ),
                                            child: Text(
                                              '${idx + 1}',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: primary,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Text(
                                              chapter['title'] as String,
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w500,
                                                color: textMain,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Text(
                                            'Trang $startPage',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: primary,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Icon(
                                            Icons.arrow_forward_ios_rounded,
                                            size: 13,
                                            color: textSub,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ],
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
    );

    return _wrapWithThemedBackdrop(
      context: context,
      child: desktopScaffold,
      lightOverlayAlpha: 0.14,
      darkOverlayAlpha: 0.70,
    );
  }

  Widget _buildDesktopMetaRow(
    String label,
    String value,
    Color textMain,
    Color textSub,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Flexible(
          child: Text(label, style: TextStyle(fontSize: 12.5, color: textSub)),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: textMain,
            ),
          ),
        ),
      ],
    );
  }

}
