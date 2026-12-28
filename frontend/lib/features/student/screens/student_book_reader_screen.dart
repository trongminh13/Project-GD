import 'dart:async';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/widgets/adaptive_portal_modal.dart';
import 'package:ashadeep/core/widgets/app_error_dialogs.dart';
import 'package:ashadeep/core/widgets/app_error_presentation.dart';
import 'package:ashadeep/core/widgets/app_status_card.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/core/widgets/spokes_spinner.dart';
import 'package:ashadeep/core/services/auth_service.dart';
import 'package:ashadeep/core/services/textbook_service.dart';
import 'package:ashadeep/utils/constants.dart' show ApiConstants;
import 'package:ashadeep/core/page_flip/page_flip_view.dart';
import 'package:ashadeep/core/page_flip/material_pdf_page_image_source.dart';
import 'package:ashadeep/core/page_flip/book_mock_content_provider.dart';
import 'package:ashadeep/features/auth/screens/login_screen.dart';

class StudentBookReaderScreen extends StatefulWidget {
  final Map<String, dynamic> data;
  final int initialPage;
  final bool? demoMode;
  final TextbookService? textbookService;
  final MaterialPdfPageImageSource? pageSource;
  final Future<String?> Function()? tokenProvider;

  const StudentBookReaderScreen({
    super.key,
    required this.data,
    this.initialPage = 1,
    this.demoMode,
    this.textbookService,
    this.pageSource,
    this.tokenProvider,
  });

  @override
  State<StudentBookReaderScreen> createState() =>
      _StudentBookReaderScreenState();
}

class _StudentBookReaderScreenState extends State<StudentBookReaderScreen> {
  late PageController _pageController;
  late PageFlipController _flipController;
  late MaterialPdfPageImageSource _pageSource;
  late int _currentPage;
  late int _totalPages;
  bool _isDarkMode = false;
  bool _isBookmarked = false;
  final Map<int, int> _bookmarkedNoteIds = {};
  bool _isZoomMode = false;
  bool _tokenReady = false;
  final Set<int> _zoomFailedPages = <int>{};
  int _zoomRetryVersion = 0;
  int? _sliderPreviewPage;
  final Map<int, int> _busyRetrySecondsByPage = <int, int>{};
  Timer? _progressSaveTimer;
  int? _lastSavedPage;
  int? _lastFlushedPage;
  bool _isSavingProgress = false;
  bool _saveFailed = false;

  TextbookService get _textbookService =>
      widget.textbookService ?? TextbookService();

  Future<String?> _resolveAuthToken() =>
      (widget.tokenProvider ?? () => AuthService().getToken())();

  bool get _demoMode => widget.demoMode ?? ApiConstants.isDemoMode;

  List<Map<String, dynamic>> get _chapters {
    if (_demoMode) return BookMockContentProvider.getChapters(widget.data);
    final raw = widget.data['chapters'];
    if (raw is List) {
      final items = raw
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .where((e) => e['title'] != null)
          .toList();
      if (items.isNotEmpty) return items;
    }
    return const [];
  }

  String get _currentChapterTitle {
    if (_demoMode) {
      return BookMockContentProvider.resolve(widget.data, _currentPage).chapterTitle;
    }
    for (final ch in _chapters) {
      final start = (ch['startPage'] as num?)?.toInt();
      final end = (ch['endPage'] as num?)?.toInt();
      if (start != null && end != null && _currentPage >= start && _currentPage <= end) {
        final title = ch['title']?.toString().trim();
        if (title != null && title.isNotEmpty) return title;
      }
    }
    return 'Chưa có dữ liệu';
  }

  @override
  void initState() {
    super.initState();
    final total = int.tryParse(widget.data['pageCount']?.toString() ?? '') ?? 110;
    _totalPages = total > 0 ? total : 110;
    _currentPage = widget.initialPage.clamp(1, _totalPages);
    _pageController = PageController(initialPage: _currentPage - 1);
    _flipController = PageFlipController();
    _tokenReady = _demoMode;
    _initPageSource();
    _loadToken();
    _loadBookNotes();
  }

  Future<void> _loadBookNotes() async {
    final bookId = widget.data['id'];
    if (bookId is! int || bookId <= 0) return;
    final notes = await _textbookService.getBookNotes(bookId);
    if (!mounted) return;
    setState(() {
      for (final n in notes) {
        final page = n['pageNumber'];
        final id = n['id'];
        if (page is int && id is int && n['noteType'] == 'BOOKMARK') {
          _bookmarkedNoteIds[page] = id;
        }
      }
      _isBookmarked = _bookmarkedNoteIds.containsKey(_currentPage);
    });
  }

  void _initPageSource() {
    if (widget.pageSource != null) {
      _pageSource = widget.pageSource!;
      return;
    }
    _pageSource = MaterialPdfPageImageSource(
      fileId: widget.data['fileId'] ?? (_demoMode && widget.data['id'] == 101 ? 1 : null),
      tokenProvider: _resolveAuthToken,
      bookData: widget.data,
      isDarkMode: _isDarkMode,
      demoMode: _demoMode,
      onBusyRetry: (pageNum, retryInSeconds) {
        if (!mounted) return;
        setState(() {
          _busyRetrySecondsByPage[pageNum] = retryInSeconds;
        });
      },
      onBusyCleared: (pageNum) {
        if (!mounted || !_busyRetrySecondsByPage.containsKey(pageNum)) return;
        setState(() {
          _busyRetrySecondsByPage.remove(pageNum);
        });
      },
    );
  }

  Future<void> _loadToken() async {
    try {
      await _resolveAuthToken();
    } catch (_) {
      // Token provider handles refresh/null on subsequent requests.
    }
    if (!mounted) return;
    setState(() {
      _tokenReady = true;
    });
  }

  @override
  void dispose() {
    _progressSaveTimer?.cancel();
    if (widget.pageSource == null) {
      _pageSource.dispose();
    }
    _pageController.dispose();
    super.dispose();
  }

  void _scheduleProgressSave() {
    if (_demoMode) return;
    final bookId = widget.data['id'];
    if (bookId is! int || bookId <= 0) return;
    _progressSaveTimer?.cancel();
    final targetPage = _currentPage;
    if (_lastSavedPage == targetPage) return;
    _progressSaveTimer = Timer(const Duration(milliseconds: 1500), () {
      _persistReadingProgress(targetPage);
    });
  }

  void _flushReadingProgress() {
    _progressSaveTimer?.cancel();
    final bookId = widget.data['id'];
    if (_demoMode || bookId is! int || bookId <= 0) return;
    final page = _currentPage;
    if (_lastSavedPage == page || _lastFlushedPage == page) return;
    _lastFlushedPage = page;
    _textbookService.updateReadingProgress(bookId, page);
  }

  Future<void> _persistReadingProgress(int page) async {
    final bookId = widget.data['id'];
    if (_demoMode || bookId is! int || bookId <= 0) return;
    if (mounted) {
      setState(() {
        _isSavingProgress = true;
        _saveFailed = false;
      });
    }
    // Đánh dấu ngay trước await để PopScope không bắn trùng PUT khi request debounce đang bay
    _lastFlushedPage = page;
    final ok = await _textbookService.updateReadingProgress(bookId, page);
    if (!mounted) return;
    setState(() {
      _isSavingProgress = false;
      if (ok) {
        _lastSavedPage = page;
        _saveFailed = false;
      } else {
        if (_lastFlushedPage == page) _lastFlushedPage = null;
        _saveFailed = true;
      }
    });
  }

  void _jumpToPage(int targetPage) {
    final clamped = targetPage.clamp(1, _totalPages);
    setState(() {
      _currentPage = clamped;
      _sliderPreviewPage = null;
      _isBookmarked = _bookmarkedNoteIds.containsKey(clamped);
    });
    _flipController.jumpTo(clamped - 1);
    if (_isZoomMode && _pageController.hasClients) {
      _pageController.jumpToPage(clamped - 1);
    }
    _scheduleProgressSave();
  }

  Future<void> _showJumpToPageDialog() async {
    final target = await showDialog<int>(
      context: context,
      builder: (_) => _JumpToPageDialog(
        initialPage: _currentPage,
        totalPages: _totalPages,
        isDarkMode: _isDarkMode,
      ),
    );
    if (target != null && mounted) {
      _jumpToPage(target);
    }
  }

  void _nextPage() {
    if (_currentPage < _totalPages) {
      if (_isZoomMode) {
        _pageController.nextPage(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeInOut,
        );
      } else {
        _flipController.next();
      }
    }
  }

  void _prevPage() {
    if (_currentPage > 1) {
      if (_isZoomMode) {
        _pageController.previousPage(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeInOut,
        );
      } else {
        _flipController.previous();
      }
    }
  }

  void _showTableOfContents() {
    final surfaceColor = _isDarkMode ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = _isDarkMode ? Colors.white : AppColors.textMain;
    final subTextColor = _isDarkMode ? Colors.grey[400]! : AppColors.textSub;
    final borderColor = _isDarkMode ? const Color(0xFF333333) : AppColors.border;

    AdaptivePortalModal.show(
      context: context,
      maxWidth: 520,
      maxHeight: 520,
      mobileBackgroundColor: surfaceColor,
      mobileShape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      builder: (ctx, isDesktop) => Material(
        color: surfaceColor,
        shape: isDesktop
            ? RoundedRectangleBorder(
                borderRadius: BorderRadius.zero,
                side: BorderSide(color: borderColor),
              )
            : null,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: isDesktop ? 520 : 480,
            maxHeight: isDesktop ? 520 : 420,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    const Icon(Icons.list_alt, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Mục lục sách điện tử',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close, size: 20, color: textColor),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, thickness: 1, color: borderColor),
              Expanded(
                child: _chapters.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            'Chưa có dữ liệu',
                            style: TextStyle(fontSize: 13, color: subTextColor),
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: _chapters.length,
                        separatorBuilder: (context, index) =>
                            Divider(height: 1, color: borderColor),
                        itemBuilder: (_, idx) {
                          final ch = _chapters[idx];
                    final isCurrent =
                        _currentPage >= ch['startPage'] &&
                        _currentPage <= ch['endPage'];
                    return ListTile(
                      dense: true,
                      leading: Icon(
                        isCurrent ? Icons.bookmark : Icons.bookmark_border,
                        color: isCurrent ? AppColors.primary : subTextColor,
                      ),
                      title: Text(
                        ch['title'],
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: isCurrent
                              ? FontWeight.bold
                              : FontWeight.w500,
                          color: isCurrent ? AppColors.primary : textColor,
                        ),
                      ),
                      trailing: Text(
                        'Tr. ${ch['startPage']}',
                        style: TextStyle(
                          fontSize: 12,
                          color: subTextColor,
                        ),
                      ),
                      onTap: () {
                        Navigator.pop(ctx);
                        final targetPage = ch['startPage'] as int;
                        _jumpToPage(targetPage);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDigitizedCanvas(int pageNum) {
    final paperText = _isDarkMode
        ? const Color(0xFFE0E0E0)
        : const Color(0xFF2C2C2C);
    final paperBorder = _isDarkMode
        ? const Color(0xFF333333)
        : const Color(0xFFE8E5DD);

    final lesson = BookMockContentProvider.resolve(widget.data, pageNum);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                lesson.chapterTitle,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                  color: _isDarkMode ? Colors.grey[400] : AppColors.textSub,
                ),
              ),
            ),
            Text(
              'TRANG $pageNum',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Divider(height: 1, color: paperBorder),
        const SizedBox(height: 16),
        Text(
          lesson.lessonTitle,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: paperText,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _isDarkMode
                ? AppColors.primary.withValues(alpha: 0.15)
                : AppColors.primary.withValues(alpha: 0.06),
            border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.auto_stories,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    lesson.tipTitle,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                lesson.tipText,
                style: TextStyle(fontSize: 12, height: 1.5, color: paperText),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          lesson.exTitle,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: paperText,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: _isDarkMode ? const Color(0xFF252525) : Colors.white,
            border: Border.all(color: paperBorder),
          ),
          child: Text(
            lesson.exContent,
            style: TextStyle(
              fontSize: 12,
              fontFamily: 'monospace',
              height: 1.6,
              color: paperText,
            ),
          ),
        ),
        if (lesson.exTitle2.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            lesson.exTitle2,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: paperText,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            lesson.exContent2,
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              fontStyle: FontStyle.italic,
              color: paperText,
            ),
          ),
        ],
        const SizedBox(height: 24),
        Divider(height: 1, color: paperBorder),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                '${lesson.footerBookName} - Đại Việt EdTech',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  color: _isDarkMode ? Colors.grey[500] : AppColors.textSub,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '- $pageNum -',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: _isDarkMode ? Colors.grey[400] : AppColors.textMain,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _reloginFromReader() async {
    await AuthService().logout();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  Widget _buildPageError(
    int pageNum, {
    required VoidCallback onRetry,
    Object? error,
  }) {
    final presentation = mapErrorPresentation(error);
    if (presentation != null) {
      // 401/423 là hộp thoại chặn; 503 thử lại tại chỗ; 403/404 dùng nút "Quay lại" đúng nghĩa.
      final VoidCallback onAction = switch (errorStatusCode(error)) {
        401 => () =>
            showSessionExpiredDialog(context, onReLogin: _reloginFromReader),
        423 => () => showAccountLockedDialog(context),
        503 => onRetry,
        _ => () => Navigator.of(context).pop(),
      };
      return SizedBox(
        height: 480,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: AppStatusCard(
              title: presentation.title,
              message: presentation.message,
              tone: presentation.tone,
              actionLabel: presentation.actionLabel,
              actionIcon: errorActionIcon(presentation),
              onRetry: onAction,
            ),
          ),
        ),
      );
    }
    final textColor = _isDarkMode ? Colors.grey[300] : AppColors.textSub;
    return SizedBox(
      height: 480,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.menu_book_outlined, size: 40, color: textColor),
              const SizedBox(height: 12),
              Text(
                'Không thể tải trang $pageNum',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: _isDarkMode ? Colors.white : AppColors.textMain,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Vui lòng kiểm tra kết nối hoặc thử lại.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: textColor),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Thử lại'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _logZoomPageError(int pageNum, Object error) {
    debugPrint('[BookReader] zoom page load error page=$pageNum error=${error.runtimeType}');
  }

  Widget _buildPageItem(int pageNum) {
    final fileId = widget.data['fileId'] ?? (_demoMode && widget.data['id'] == 101 ? 1 : null);
    final paperBg = _isDarkMode
        ? const Color(0xFF1E1E1E)
        : const Color(0xFFFCFBF7);
    final paperBorder = _isDarkMode
        ? const Color(0xFF333333)
        : const Color(0xFFE8E5DD);

    Widget content;
    if (_demoMode) {
      content = _buildDigitizedCanvas(pageNum);
    } else if (fileId == null) {
      content = _buildPageError(pageNum, onRetry: () {
        setState(() {
          _zoomFailedPages.remove(pageNum);
          _zoomRetryVersion++;
        });
      }, error: null);
    } else if (_zoomFailedPages.contains(pageNum)) {
      content = _buildPageError(pageNum, onRetry: () {
        setState(() {
          _zoomFailedPages.remove(pageNum);
          _zoomRetryVersion++;
        });
      }, error: null);
    } else {
      content = _ZoomPdfPageImage(
        key: ValueKey('book-page-$fileId-$pageNum-$_zoomRetryVersion'),
        source: _pageSource,
        pageNum: pageNum,
        retryVersion: _zoomRetryVersion,
        isDarkMode: _isDarkMode,
        busyRetrySeconds: _busyRetrySecondsByPage[pageNum],
        errorBuilder: (error, retry) {
          _logZoomPageError(pageNum, error);
          return _buildPageError(
            pageNum,
            error: error,
            onRetry: retry,
          );
        },
      );
    }

    return InteractiveViewer(
      minScale: 1.0,
      maxScale: 3.5,
      clipBehavior: Clip.none,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Container(
            constraints: const BoxConstraints(minHeight: 520),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: paperBg,
              border: Border.all(color: paperBorder),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: _isDarkMode ? 0.35 : 0.08,
                  ),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: content,
          ),
        ),
      ),
    );
  }

  Future<void> _toggleBookmark() async {
    final targetPage = _currentPage;
    final adding = !_isBookmarked;
    final bookId = widget.data['id'];
    setState(() {
      _isBookmarked = adding;
    });

    if (_demoMode || bookId is! int || bookId <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            adding
                ? 'Đã đánh dấu trang $targetPage'
                : 'Đã bỏ đánh dấu trang $targetPage',
          ),
          duration: const Duration(seconds: 1),
        ),
      );
      return;
    }

    if (adding) {
      final saved = await _textbookService.addBookNote(
        textbookId: bookId,
        pageNumber: targetPage,
        noteType: 'BOOKMARK',
      );
      if (!mounted) return;
      final id = saved?['id'];
      if (id is int) {
        _bookmarkedNoteIds[targetPage] = id;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Đã đánh dấu trang $targetPage'),
            duration: const Duration(seconds: 1),
          ),
        );
      } else {
        setState(() {
          if (_currentPage == targetPage) _isBookmarked = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không thể đánh dấu trang. Vui lòng thử lại.'),
            duration: Duration(seconds: 2),
          ),
        );
      }
      return;
    }

    final existingId = _bookmarkedNoteIds.remove(targetPage);
    if (existingId != null) {
      final ok = await _textbookService.deleteBookNote(existingId);
      if (!mounted) return;
      if (!ok) {
        _bookmarkedNoteIds[targetPage] = existingId;
        setState(() {
          if (_currentPage == targetPage) _isBookmarked = true;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không thể bỏ đánh dấu trang. Vui lòng thử lại.'),
            duration: Duration(seconds: 2),
          ),
        );
        return;
      }
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Đã bỏ đánh dấu trang $targetPage'),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  String get _progressStatusText {
    if (_demoMode) return 'Đã tự động lưu trang $_currentPage';
    if (_isSavingProgress) return 'Đang lưu trang $_currentPage...';
    if (_lastSavedPage == _currentPage) return 'Đã lưu trang $_currentPage';
    if (_saveFailed) return 'Chưa lưu được tiến độ — sẽ thử lại';
    return 'Sẽ lưu trang $_currentPage';
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.data['title'] ?? 'Sách học';
    final subject = widget.data['subjectName'] ?? 'Toán';
    final displayPage = _sliderPreviewPage ?? _currentPage;
    final progressSaved = _demoMode || _lastSavedPage == _currentPage;
    final progressColor = _saveFailed
        ? AppColors.warning
        : (progressSaved ? AppColors.success : (_isDarkMode ? Colors.grey[400]! : AppColors.textSub));

    final scaffold = Scaffold(
      backgroundColor: _isDarkMode
          ? const Color(0xFF121212)
          : const Color(0xFFF0EFEB),
      appBar: AppBar(
        backgroundColor: _isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back,
            color: _isDarkMode ? Colors.white : AppColors.textMain,
          ),
          onPressed: () {
            // PopScope.onPopInvokedWithResult đảm nhiệm flush tiến độ duy nhất khi thoát.
            Navigator.of(context).pop(_currentPage);
          },
          tooltip: 'Thoát trình đọc',
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: _isDarkMode ? Colors.white : AppColors.textMain,
              ),
            ),
            InkWell(
              onTap: _showJumpToPageDialog,
              child: Text(
                '$subject · Đang đọc trang $displayPage / $_totalPages',
                style: TextStyle(
                  fontSize: 11,
                  color: _isDarkMode ? Colors.grey[400] : AppColors.textSub,
                  decoration: TextDecoration.underline,
                  decorationStyle: TextDecorationStyle.dotted,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(
              _isBookmarked ? Icons.bookmark : Icons.bookmark_border,
              color: _isBookmarked
                  ? AppColors.primary
                  : (_isDarkMode ? Colors.white : AppColors.textMain),
            ),
            tooltip: 'Đánh dấu trang',
            onPressed: _toggleBookmark,
          ),
          IconButton(
            icon: Icon(
              _isDarkMode
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
              color: _isDarkMode ? Colors.amber : AppColors.textMain,
            ),
            tooltip: _isDarkMode ? 'Chế độ ban ngày' : 'Chế độ ban đêm',
            onPressed: () {
              setState(() {
                _isDarkMode = !_isDarkMode;
                // Sách thật không đổi ảnh theo theme: giữ nguyên _pageSource để không mất cache byte & Signed URL.
                if (_demoMode) {
                  _initPageSource();
                }
              });
            },
          ),
          IconButton(
            icon: Icon(
              _isZoomMode ? Icons.auto_stories : Icons.zoom_in,
              color: _isZoomMode
                  ? AppColors.primary
                  : (_isDarkMode ? Colors.white : AppColors.textMain),
            ),
            tooltip: _isZoomMode
                ? 'Chuyển sang chế độ lật sách 3D'
                : 'Chuyển sang chế độ phóng to chi tiết',
            onPressed: () {
              setState(() {
                _isZoomMode = !_isZoomMode;
              });
              if (_isZoomMode) {
                _pageController = PageController(initialPage: _currentPage - 1);
              } else {
                _flipController.jumpTo(_currentPage - 1);
              }
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    _isZoomMode
                        ? 'Chế độ Phóng to: Dùng 2 ngón tay hoặc con lăn để zoom'
                        : 'Chế độ Lật sách 3D: Vuốt góc hoặc chạm mép để lật trang',
                  ),
                  duration: const Duration(seconds: 1),
                ),
              );
            },
          ),
          IconButton(
            icon: Icon(
              Icons.menu_book_outlined,
              color: _isDarkMode ? Colors.white : AppColors.textMain,
            ),
            tooltip: 'Mục lục',
            onPressed: _showTableOfContents,
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Divider(
            height: 1,
            thickness: 1,
            color: _isDarkMode ? const Color(0xFF333333) : AppColors.border,
          ),
        ),
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: _isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
            child: Row(
              children: [
                Icon(
                  Icons.menu_book,
                  size: 14,
                  color: _isDarkMode ? Colors.grey[400] : AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _currentChapterTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                      color: _isDarkMode ? Colors.grey[400] : AppColors.textSub,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    _isZoomMode ? 'Chế độ Phóng to' : 'Chế độ Lật 3D',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            thickness: 1,
            color: _isDarkMode ? const Color(0xFF333333) : AppColors.border,
          ),
          Expanded(
            child: !_tokenReady
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SpokesSpinner(size: 40, color: AppColors.primary),
                        const SizedBox(height: 12),
                        Text(
                          'Đang chuẩn bị phiên đọc...',
                          style: TextStyle(
                            fontSize: 12,
                            color: _isDarkMode ? Colors.grey[400] : AppColors.textSub,
                          ),
                        ),
                      ],
                    ),
                  )
                : _isZoomMode
                ? PageView.builder(
                    controller: _pageController,
                    physics: const BouncingScrollPhysics(),
                    itemCount: _totalPages,
                    onPageChanged: (index) {
                      final nextPage = index + 1;
                      setState(() {
                        _currentPage = nextPage;
                        _isBookmarked = _bookmarkedNoteIds.containsKey(nextPage);
                      });
                      _flipController.jumpTo(index);
                      _scheduleProgressSave();
                    },
                    itemBuilder: (context, index) {
                      return _buildPageItem(index + 1);
                    },
                  )
                : PageFlipView(
                    pageCount: _totalPages,
                    source: _pageSource,
                    initialPage: _currentPage - 1,
                    controller: _flipController,
                    aspectRatio: 1 / 1.4142,
                    paperColor: _isDarkMode
                        ? const Color(0xFF1E1E1E)
                        : const Color(0xFFFCFBF7),
                    backColor: _isDarkMode
                        ? const Color(0xFF2A2A2A)
                        : const Color(0xFFF8F9FA),
                    shadow: true,
                    hintOnOpen: true,
                    detailedLoadingBuilder: (context, pageIndex) {
                      final p = pageIndex + 1;
                      return ReaderPageLoadingSkeleton(
                        pageNum: p,
                        isDarkMode: _isDarkMode,
                        busyRetrySeconds: _busyRetrySecondsByPage[p],
                      );
                    },
                    detailedErrorBuilder: (context, pageIndex, error, retry) {
                      return _buildPageError(
                        pageIndex + 1,
                        onRetry: retry,
                        error: error,
                      );
                    },
                    onPageChanged: (pageIndex) {
                      final nextPage = pageIndex + 1;
                      setState(() {
                        _currentPage = nextPage;
                        _isBookmarked = _bookmarkedNoteIds.containsKey(nextPage);
                      });
                      if (_pageController.hasClients) {
                        _pageController.jumpToPage(pageIndex);
                      }
                      _scheduleProgressSave();
                    },
                  ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: _isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
          border: Border(
            top: BorderSide(
              color: _isDarkMode ? const Color(0xFF333333) : AppColors.border,
              width: 1.0,
            ),
          ),
        ),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: ResponsiveWebFrame.isDesktop(context)
                  ? 880
                  : double.infinity,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.chevron_left),
                      color: _currentPage > 1
                          ? (_isDarkMode ? Colors.white : AppColors.textMain)
                          : Colors.grey[400],
                      onPressed: _currentPage > 1 ? _prevPage : null,
                      tooltip: 'Trang trước',
                    ),
                    Expanded(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          activeTrackColor: AppColors.primary,
                          inactiveTrackColor: _isDarkMode
                              ? Colors.grey[800]
                              : AppColors.border,
                          thumbColor: AppColors.primary,
                          trackHeight: 3.0,
                        ),
                        child: Slider(
                          min: 1.0,
                          max: _totalPages.toDouble(),
                          value: displayPage.toDouble(),
                          divisions: _totalPages > 1 ? _totalPages - 1 : 1,
                          label: 'Trang $displayPage',
                          onChanged: (val) {
                            final preview = val.round().clamp(1, _totalPages);
                            if (preview != _sliderPreviewPage) {
                              setState(() {
                                _sliderPreviewPage = preview;
                              });
                            }
                          },
                          onChangeEnd: (val) {
                            final target = val.round().clamp(1, _totalPages);
                            _jumpToPage(target);
                          },
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right),
                      color: _currentPage < _totalPages
                          ? (_isDarkMode ? Colors.white : AppColors.textMain)
                          : Colors.grey[400],
                      onPressed: _currentPage < _totalPages ? _nextPage : null,
                      tooltip: 'Trang sau',
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Tiến độ: ${((displayPage / _totalPages) * 100).toInt()}%',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _isDarkMode ? Colors.grey[400] : AppColors.textSub,
                        ),
                      ),
                      Flexible(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _saveFailed
                                  ? Icons.cloud_off_outlined
                                  : (progressSaved
                                      ? Icons.check_circle_outline
                                      : Icons.schedule_outlined),
                              size: 12,
                              color: progressColor,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                _progressStatusText,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: progressColor,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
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

    return PopScope(
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) _flushReadingProgress();
      },
      child: ResponsiveWebFrame.wrap(context, ClipRect(child: scaffold)),
    );
  }
}

/// Hộp thoại nhảy nhanh tới số trang, tự quản và dispose TextEditingController đúng lifecycle.
class _JumpToPageDialog extends StatefulWidget {
  const _JumpToPageDialog({
    required this.initialPage,
    required this.totalPages,
    required this.isDarkMode,
  });

  final int initialPage;
  final int totalPages;
  final bool isDarkMode;

  @override
  State<_JumpToPageDialog> createState() => _JumpToPageDialogState();
}

class _JumpToPageDialogState extends State<_JumpToPageDialog> {
  late final TextEditingController _controller;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '${widget.initialPage}');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final parsed = int.tryParse(_controller.text.trim());
    if (parsed == null || parsed < 1 || parsed > widget.totalPages) {
      setState(() {
        _errorText = 'Nhập số trang từ 1 đến ${widget.totalPages}';
      });
      return;
    }
    Navigator.pop(context, parsed);
  }

  @override
  Widget build(BuildContext context) {
    final surfaceColor = widget.isDarkMode ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = widget.isDarkMode ? Colors.white : AppColors.textMain;
    return AlertDialog(
      backgroundColor: surfaceColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      title: Text(
        'Chuyển nhanh tới trang',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: textColor),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        style: TextStyle(color: textColor),
        decoration: InputDecoration(
          hintText: '1 – ${widget.totalPages}',
          errorText: _errorText,
          border: const OutlineInputBorder(borderRadius: BorderRadius.zero),
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Đi tới'),
        ),
      ],
    );
  }
}

/// Skeleton tải trang sách theo giai đoạn (0–3s, >3s và khi backend retry HTTP 503).
class ReaderPageLoadingSkeleton extends StatefulWidget {
  const ReaderPageLoadingSkeleton({
    super.key,
    required this.pageNum,
    required this.isDarkMode,
    this.busyRetrySeconds,
  });

  final int pageNum;
  final bool isDarkMode;
  final int? busyRetrySeconds;

  @override
  State<ReaderPageLoadingSkeleton> createState() =>
      _ReaderPageLoadingSkeletonState();
}

class _ReaderPageLoadingSkeletonState extends State<ReaderPageLoadingSkeleton> {
  Timer? _slowTimer;
  bool _isSlow = false;

  @override
  void initState() {
    super.initState();
    _slowTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      setState(() {
        _isSlow = true;
      });
    });
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    super.dispose();
  }

  String get _statusMessage {
    final retrySec = widget.busyRetrySeconds;
    if (retrySec != null) {
      return 'Hệ thống đang bận, tự thử lại sau $retrySec giây...';
    }
    if (_isSlow) {
      return 'Trang này đang được xử lý, vui lòng đợi chút...';
    }
    return 'Đang mở trang ${widget.pageNum}...';
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = widget.isDarkMode
        ? const Color(0xFF232323)
        : const Color(0xFFF4F1E8);
    final barColor = widget.isDarkMode
        ? const Color(0xFF333333)
        : const Color(0xFFE5E0D3);
    final textColor = widget.isDarkMode ? Colors.grey[300] : AppColors.textSub;

    return Center(
      child: AspectRatio(
        aspectRatio: 1 / 1.4142,
        child: Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: bgColor,
            border: Border.all(color: barColor),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SpokesSpinner(size: 38, color: AppColors.primary),
              const SizedBox(height: 14),
              Text(
                _statusMessage,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: textColor, height: 1.4),
              ),
              const SizedBox(height: 20),
              FractionallySizedBox(
                widthFactor: 0.72,
                child: Container(height: 8, color: barColor),
              ),
              const SizedBox(height: 10),
              FractionallySizedBox(
                widthFactor: 0.56,
                child: Container(height: 8, color: barColor),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Hiển thị ảnh trang ở chế độ Phóng to (Zoom) dùng chung cache/Signed URL/retry 503 từ [MaterialPdfPageImageSource].
class _ZoomPdfPageImage extends StatefulWidget {
  const _ZoomPdfPageImage({
    super.key,
    required this.source,
    required this.pageNum,
    required this.retryVersion,
    required this.isDarkMode,
    required this.busyRetrySeconds,
    required this.errorBuilder,
  });

  final MaterialPdfPageImageSource source;
  final int pageNum;
  final int retryVersion;
  final bool isDarkMode;
  final int? busyRetrySeconds;
  final Widget Function(Object error, VoidCallback retry) errorBuilder;

  @override
  State<_ZoomPdfPageImage> createState() => _ZoomPdfPageImageState();
}

class _ZoomPdfPageImageState extends State<_ZoomPdfPageImage> {
  late Future<Uint8List> _bytesFuture;

  @override
  void initState() {
    super.initState();
    _bytesFuture = widget.source.loadPageBytes(widget.pageNum, fallbackDpi: 115);
  }

  @override
  void didUpdateWidget(covariant _ZoomPdfPageImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageNum != widget.pageNum ||
        oldWidget.retryVersion != widget.retryVersion ||
        oldWidget.source != widget.source) {
      _reload();
    }
  }

  void _reload() {
    _bytesFuture = widget.source.loadPageBytes(widget.pageNum, fallbackDpi: 115);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: _bytesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return ReaderPageLoadingSkeleton(
            pageNum: widget.pageNum,
            isDarkMode: widget.isDarkMode,
            busyRetrySeconds: widget.busyRetrySeconds,
          );
        }
        if (snapshot.hasError || !snapshot.hasData) {
          final err = snapshot.error ??
              const BookPageLoadException(
                kind: BookPageLoadFailureKind.unknown,
                userMessage: 'Không thể tải trang sách lúc này. Vui lòng thử lại.',
                logMessage: 'zoom-empty-bytes',
              );
          return widget.errorBuilder(err, () {
            setState(_reload);
          });
        }
        return Image.memory(
          snapshot.data!,
          fit: BoxFit.contain,
          gaplessPlayback: true,
        );
      },
    );
  }
}
