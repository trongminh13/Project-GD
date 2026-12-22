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

  const StudentBookReaderScreen({
    super.key,
    required this.data,
    this.initialPage = 1,
    this.demoMode,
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
  String? _jwtToken;
  bool _tokenReady = false;
  final Set<int> _zoomFailedPages = <int>{};
  int _zoomRetryVersion = 0;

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
    final notes = await TextbookService().getBookNotes(bookId);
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
    _pageSource = MaterialPdfPageImageSource(
      fileId: widget.data['fileId'] ?? (_demoMode && widget.data['id'] == 101 ? 1 : null),
      tokenProvider: () => AuthService().getToken(),
      bookData: widget.data,
      isDarkMode: _isDarkMode,
      demoMode: _demoMode,
    );
  }

  Future<void> _loadToken() async {
    String? token;
    try {
      token = await AuthService().getToken();
    } catch (_) {
      token = null;
    }
    if (!mounted) return;
    setState(() {
      _jwtToken = token;
      _tokenReady = true;
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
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
    AdaptivePortalModal.show(
      context: context,
      maxWidth: 520,
      maxHeight: 520,
      mobileBackgroundColor: Colors.white,
      mobileShape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      builder: (ctx, isDesktop) => Material(
        color: Colors.white,
        shape: isDesktop
            ? const RoundedRectangleBorder(
                borderRadius: BorderRadius.zero,
                side: BorderSide(color: AppColors.border),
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
                    const Expanded(
                      child: Text(
                        'Mục lục sách điện tử',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textMain,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 20),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, thickness: 1, color: AppColors.border),
              Expanded(
                child: _chapters.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: Text(
                            'Chưa có dữ liệu',
                            style: TextStyle(fontSize: 13, color: AppColors.textSub),
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: _chapters.length,
                        separatorBuilder: (context, index) =>
                            const Divider(height: 1, color: AppColors.border),
                        itemBuilder: (_, idx) {
                          final ch = _chapters[idx];
                    final isCurrent =
                        _currentPage >= ch['startPage'] &&
                        _currentPage <= ch['endPage'];
                    return ListTile(
                      dense: true,
                      leading: Icon(
                        isCurrent ? Icons.bookmark : Icons.bookmark_border,
                        color: isCurrent ? AppColors.primary : AppColors.textSub,
                      ),
                      title: Text(
                        ch['title'],
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: isCurrent
                              ? FontWeight.bold
                              : FontWeight.w500,
                          color: isCurrent
                              ? AppColors.primary
                              : AppColors.textMain,
                        ),
                      ),
                      trailing: Text(
                        'Tr. ${ch['startPage']}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSub,
                        ),
                      ),
                      onTap: () {
                        Navigator.pop(ctx);
                        final targetPage = ch['startPage'] as int;
                        setState(() {
                          _currentPage = targetPage;
                        });
                        _flipController.jumpTo(targetPage - 1);
                        if (_isZoomMode && _pageController.hasClients) {
                          _pageController.jumpToPage(targetPage - 1);
                        }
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
      // 401/423 là hộp thoại chặn; 403/404 dùng nút "Quay lại" đúng nghĩa.
      final VoidCallback onAction = switch (errorStatusCode(error)) {
        401 => () =>
            showSessionExpiredDialog(context, onReLogin: _reloginFromReader),
        423 => () => showAccountLockedDialog(context),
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
    debugPrint('[BookReader] zoom page load error page=$pageNum network/CORS (không xác định) error=${error.runtimeType}');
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
      final pageUrl =
          '${ApiConstants.baseUrl}/materials/files/$fileId/pages/$pageNum?dpi=115&_r=$_zoomRetryVersion';
      content = Image.network(
        pageUrl,
        key: ValueKey('book-page-$fileId-$pageNum-$_zoomRetryVersion'),
        headers: _jwtToken != null ? {'Authorization': 'Bearer $_jwtToken'} : null,
        fit: BoxFit.contain,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return SizedBox(
            height: 480,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SpokesSpinner(size: 40, color: AppColors.primary),
                  const SizedBox(height: 12),
                  Text(
                    'Đang tải trang $pageNum...',
                    style: TextStyle(
                      fontSize: 12,
                      color: _isDarkMode ? Colors.grey[400] : AppColors.textSub,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
        errorBuilder: (context, error, stackTrace) {
          _logZoomPageError(pageNum, error);
          // Không cache lỗi: cho phép Thử lại gọi lại thật bằng cách đổi key/version.
          return _buildPageError(pageNum, onRetry: () {
            setState(() {
              _zoomFailedPages.remove(pageNum);
              _zoomRetryVersion++;
            });
          });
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

  @override
  Widget build(BuildContext context) {
    final title = widget.data['title'] ?? 'Sách học';
    final subject = widget.data['subjectName'] ?? 'Toán';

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
            final bookId = widget.data['id'];
            if (bookId is int && bookId > 0) {
              TextbookService().updateReadingProgress(bookId, _currentPage);
            }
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
            Text(
              '$subject · Đang đọc trang $_currentPage / $_totalPages',
              style: TextStyle(
                fontSize: 11,
                color: _isDarkMode ? Colors.grey[400] : AppColors.textSub,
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
            onPressed: () {
              setState(() {
                _isBookmarked = !_isBookmarked;
              });
              final bookId = widget.data['id'];
              if (bookId is int && bookId > 0) {
                if (_isBookmarked) {
                  TextbookService()
                      .addBookNote(
                        textbookId: bookId,
                        pageNumber: _currentPage,
                        noteType: 'BOOKMARK',
                      )
                      .then((saved) {
                        final id = saved?['id'];
                        if (id is int && mounted) {
                          _bookmarkedNoteIds[_currentPage] = id;
                        }
                      });
                } else {
                  final existingId = _bookmarkedNoteIds.remove(_currentPage);
                  if (existingId != null) {
                    TextbookService().deleteBookNote(existingId);
                  }
                }
              }
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    _isBookmarked
                        ? 'Đã đánh dấu trang $_currentPage'
                        : 'Đã bỏ đánh dấu trang $_currentPage',
                  ),
                  duration: const Duration(seconds: 1),
                ),
              );
            },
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
                      setState(() {
                        _currentPage = index + 1;
                      });
                      _flipController.jumpTo(index);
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
                    detailedErrorBuilder: (context, pageIndex, error, retry) {
                      return _buildPageError(
                        pageIndex + 1,
                        onRetry: retry,
                        error: error,
                      );
                    },
                    onPageChanged: (pageIndex) {
                      setState(() {
                        _currentPage = pageIndex + 1;
                      });
                      if (_pageController.hasClients) {
                        _pageController.jumpToPage(pageIndex);
                      }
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
                          value: _currentPage.toDouble(),
                          divisions: _totalPages > 1 ? _totalPages - 1 : 1,
                          onChanged: (val) {
                            final target = val.toInt();
                            if (target != _currentPage) {
                              setState(() {
                                _currentPage = target;
                              });
                              _flipController.jumpTo(target - 1);
                              if (_isZoomMode && _pageController.hasClients) {
                                _pageController.jumpToPage(target - 1);
                              }
                            }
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
                        'Tiến độ: ${((_currentPage / _totalPages) * 100).toInt()}%',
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
                            const Icon(
                              Icons.check_circle_outline,
                              size: 12,
                              color: AppColors.success,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'Đã tự động lưu trang $_currentPage',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.success,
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

    return ResponsiveWebFrame.wrap(context, ClipRect(child: scaffold));
  }
}
