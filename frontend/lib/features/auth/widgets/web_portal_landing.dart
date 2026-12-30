import 'package:ashadeep/core/intro/live_chatbot_fab.dart';
import 'package:ashadeep/core/models/user.dart';
import 'package:ashadeep/core/services/support_lead_service.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/widgets/app_brand_logo.dart';
import 'package:ashadeep/core/widgets/floating_support_dialogs.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/features/auth/widgets/web_motion_widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Trang chủ Cổng thông tin Giáo dục trên Desktop Web (>= 960px),
/// thiết kế theo bố cục 11 tầng tổng quát của mẫu Education Landing Page
/// (đã loại bỏ hoàn toàn các thành phần riêng/tư của mẫu gốc).
class WebPortalLanding extends StatefulWidget {
  final void Function({UserRole? presetRole}) onOpenLogin;

  const WebPortalLanding({super.key, required this.onOpenLogin});

  @override
  State<WebPortalLanding> createState() => _WebPortalLandingState();
}

class _WebPortalLandingState extends State<WebPortalLanding>
    with SingleTickerProviderStateMixin {
  static const Color _kNavy = Color(0xFF04091E);
  static const Color _kNavySurface = Color(0xFF0E1532);
  static const Color _kPrimaryOnDark = Color(0xFF60A5FA);
  static const Color _kPrimary = AppColors.primary;
  static const Color _kPrimaryHover = Color(0xFF1B43A0);
  static const Color _kStarAmber = Color(0xFFF59E0B);
  static const Color _kSurfaceWhite = Color(0xFFFFFFFF);
  static const Color _kSurfaceSoft = Color(0xFFF9F9FF);
  static const Color _kTextDark = Color(0xFF222222);
  static const Color _kTextBody = Color(0xFF666A73);
  static const Color _kBorder = Color(0xFFE6E8F0);
  static const double _kMaxContainerWidth = 1140;

  final _scrollController = ScrollController();
  final _isHeaderScrolled = ValueNotifier<bool>(false);
  final _heroOverlayBucket = ValueNotifier<int>(0);
  double _currentHeroHeight = 0;
  bool _disableAnim = false;
  late final AnimationController _heroZoomController;
  late final Animation<double> _heroZoom;
  bool _heroZoomInitialized = false;

  final _headerKey = GlobalKey();
  final _heroKey = GlobalKey();
  double _measuredHeaderHeight = 0.0;
  final _programsKey = GlobalKey();
  final _consultKey = GlobalKey();
  final _eventsKey = GlobalKey();
  final _newsKey = GlobalKey();
  final _contactKey = GlobalKey();

  final _consultFormKey = GlobalKey<FormState>();
  final _consultNameCtrl = TextEditingController();
  final _consultPhoneCtrl = TextEditingController();
  final _consultEmailCtrl = TextEditingController();
  String _selectedConsultLevel = 'Tiểu học';
  String? _consultFeedback;

  final _newsletterEmailCtrl = TextEditingController();
  String? _newsletterFeedback;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _heroZoomController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _heroZoom = Tween<double>(begin: 1.05, end: 1.0).animate(
      CurvedAnimation(parent: _heroZoomController, curve: Curves.easeOutCubic),
    );
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final offset = _scrollController.offset;
    final scrolled = offset > 100.0;
    if (_isHeaderScrolled.value != scrolled) {
      _isHeaderScrolled.value = scrolled;
    }
    if (_disableAnim || _currentHeroHeight <= 0) {
      if (_heroOverlayBucket.value != 0) {
        _heroOverlayBucket.value = 0;
      }
      return;
    }
    final threshold = _currentHeroHeight * 0.72;
    final bucket = offset >= threshold
        ? 20
        : ((offset / threshold).clamp(0.0, 1.0) * 20).round();
    if (_heroOverlayBucket.value != bucket) {
      _heroOverlayBucket.value = bucket;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnim = MediaQuery.disableAnimationsOf(context);
    if (_heroZoomInitialized) return;
    _heroZoomInitialized = true;
    if (_disableAnim) {
      _heroZoomController.value = 1.0;
    } else {
      _heroZoomController.forward();
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _isHeaderScrolled.dispose();
    _heroOverlayBucket.dispose();
    _heroZoomController.dispose();
    _scrollController.dispose();
    _consultNameCtrl.dispose();
    _consultPhoneCtrl.dispose();
    _consultEmailCtrl.dispose();
    _newsletterEmailCtrl.dispose();
    super.dispose();
  }

  void _scrollToSection(GlobalKey key) {
    final targetContext = key.currentContext;
    if (targetContext != null) {
      Scrollable.ensureVisible(
        targetContext,
        alignment: 0.08,
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _submitConsultForm() {
    if (!(_consultFormKey.currentState?.validate() ?? false)) return;
    SupportLeadService().submitConsultation(
      fullName: _consultNameCtrl.text,
      phone: _consultPhoneCtrl.text,
      email: _consultEmailCtrl.text,
      educationLevel: _selectedConsultLevel,
      source: 'LANDING_CONSULT_FORM',
    );
    setState(() {
      _consultFeedback =
          'Đã tiếp nhận thông tin tư vấn cấp $_selectedConsultLevel. Văn phòng nhà trường sẽ liên hệ sớm.';
      _consultNameCtrl.clear();
      _consultPhoneCtrl.clear();
      _consultEmailCtrl.clear();
    });
  }

  void _submitNewsletter() {
    final email = _newsletterEmailCtrl.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() {
        _newsletterFeedback = 'Vui lòng nhập địa chỉ email hợp lệ.';
      });
      return;
    }
    SupportLeadService().subscribeNewsletter(
      email: email,
      source: 'LANDING_FOOTER',
    );
    setState(() {
      _newsletterFeedback = 'Đã đăng ký nhận thông báo tới $email.';
      _newsletterEmailCtrl.clear();
    });
  }

  void _syncHeaderHeight() {
    if (!mounted) return;
    final ctx = _headerKey.currentContext;
    if (ctx == null) return;
    final box = ctx.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final h = box.size.height;
    if ((h - _measuredHeaderHeight).abs() > 0.5) {
      setState(() => _measuredHeaderHeight = h);
    }
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncHeaderHeight());
    final heroHeight = (MediaQuery.sizeOf(context).height * 0.78).clamp(
      560.0,
      720.0,
    );
    _currentHeroHeight = heroHeight;

    return Container(
      color: _kSurfaceWhite,
      child: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: heroHeight + 90,
            child: _buildFixedHeroBackdrop(context, heroHeight),
          ),
          SingleChildScrollView(
            controller: _scrollController,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeroAndFeaturesSection(context, heroHeight),
                _buildProgramsSection(context),
                _buildConsultSplitSection(context),
                _buildEventsSection(context),
                _buildTestimonialsSection(context),
                _buildMidPageCtaSection(context),
                _buildNewsSection(context),
                _buildSecondaryCtaRibbon(context),
                _buildFooterSection(context),
              ],
            ),
          ),
          Positioned(
            key: _headerKey,
            top: 0,
            left: 0,
            right: 0,
            child: _buildStickyTwoTierHeader(context),
          ),
          if (ResponsiveWebFrame.isDesktop(context))
            Positioned(
              right: 24,
              bottom: 24,
              child: buildStandardSupportDock(
                context,
                consultationSubtitle: 'Giải đáp tuyển sinh & học liệu',
                thirdTitle: 'Hotline & Liên hệ',
                thirdSubtitle: 'Tổng đài 1900 8888',
              ),
            ),
          const LiveChatbotFab(leftOffset: 24, bottomOffset: 24),
        ],
      ),
    );
  }

  void _openMobileNavMenu(BuildContext context) {
    final items = <({String label, IconData icon, GlobalKey target})>[
      (label: 'Trang chủ', icon: Icons.home_outlined, target: _heroKey),
      (label: 'Chương trình', icon: Icons.menu_book_outlined, target: _programsKey),
      (label: 'Tư vấn', icon: Icons.support_agent_outlined, target: _consultKey),
      (label: 'Sự kiện', icon: Icons.event_outlined, target: _eventsKey),
      (label: 'Tin tức', icon: Icons.newspaper_outlined, target: _newsKey),
      (label: 'Liên hệ', icon: Icons.call_outlined, target: _contactKey),
    ];

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _kNavySurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final item in items)
                  ListTile(
                    leading: Icon(item.icon, color: Colors.white70),
                    title: Text(
                      item.label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) {
                          _scrollToSection(item.target);
                        }
                      });
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Tầng 1: Header 2 tầng (thanh thông tin trên + thanh menu sticky bên dưới).
  Widget _buildStickyTwoTierHeader(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isMobile = width < 768;
    final isCompactNav = width < 1024;

    final brandWidget = InkWell(
      onTap: () => _scrollToSection(_heroKey),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppBrandLogo(
            size: isMobile ? 28 : 32,
            borderRadius: BorderRadius.circular(6),
            backgroundColor: Colors.white,
            padding: const EdgeInsets.all(3),
            fit: BoxFit.contain,
            fallbackIconColor: _kPrimary,
          ),
          SizedBox(width: isMobile ? 8 : 10),
          Flexible(
            child: Text(
              'GIÁO DỤC ĐẠI VIỆT',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: isMobile ? 13.5 : 15,
                fontWeight: FontWeight.w800,
                letterSpacing: isMobile ? 0.6 : 1.1,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );

    final mainNavBar = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 16 : 28,
        vertical: isMobile ? 10 : 12,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _kMaxContainerWidth),
          child: SizedBox(
            width: double.infinity,
            child: isCompactNav
                ? Row(
                    children: [
                      Expanded(child: brandWidget),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: () => widget.onOpenLogin(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _kPrimary,
                          foregroundColor: Colors.white,
                          overlayColor: _kPrimaryHover,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        child: const Text(
                          'Đăng nhập',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        key: const ValueKey('landing-mobile-menu-btn'),
                        tooltip: 'Menu',
                        onPressed: () => _openMobileNavMenu(context),
                        icon: const Icon(
                          Icons.menu_rounded,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  )
                : Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 16,
                    runSpacing: 10,
                    children: [
                      brandWidget,
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 4,
                        runSpacing: 6,
                        children: [
                          _HeaderNavItem(
                            label: 'Trang chủ',
                            onTap: () => _scrollToSection(_heroKey),
                          ),
                          _HeaderNavItem(
                            label: 'Chương trình',
                            onTap: () => _scrollToSection(_programsKey),
                          ),
                          _HeaderNavItem(
                            label: 'Tư vấn',
                            onTap: () => _scrollToSection(_consultKey),
                          ),
                          _HeaderNavItem(
                            label: 'Sự kiện',
                            onTap: () => _scrollToSection(_eventsKey),
                          ),
                          _HeaderNavItem(
                            label: 'Tin tức',
                            onTap: () => _scrollToSection(_newsKey),
                          ),
                          _HeaderNavItem(
                            label: 'Liên hệ',
                            onTap: () => _scrollToSection(_contactKey),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: () => widget.onOpenLogin(),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _kPrimary,
                              foregroundColor: Colors.white,
                              overlayColor: _kPrimaryHover,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 11,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            child: const Text(
                              'Đăng nhập cổng trường',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );

    return RepaintBoundary(
      key: const ValueKey('landing-sticky-header'),
      child: ValueListenableBuilder<bool>(
        valueListenable: _isHeaderScrolled,
        child: mainNavBar,
        builder: (context, scrolled, navChild) {
          return AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            width: double.infinity,
            decoration: BoxDecoration(
              color: scrolled
                  ? _kNavy.withValues(alpha: 0.94)
                  : Colors.transparent,
              border: Border(
                bottom: BorderSide(
                  color: scrolled
                      ? Colors.white.withValues(alpha: 0.12)
                      : Colors.transparent,
                ),
              ),
              boxShadow: scrolled
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.18),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!isMobile)
                  _HeaderTopBar(
                    onNewsTap: () => _scrollToSection(_newsKey),
                    onHelpTap: () => _scrollToSection(_contactKey),
                  ),
                navChild!,
              ],
            ),
          );
        },
      ),
    );
  }

  /// Nền ảnh Hero cố định tại đỉnh trang để tạo chiều sâu khi cuộn.
  Widget _buildFixedHeroBackdrop(BuildContext context, double heroHeight) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedBuilder(
                animation: _heroZoom,
                builder: (context, child) =>
                    Transform.scale(scale: _heroZoom.value, child: child),
                child: Image.asset(
                  'images/bg_library.jpg',
                  fit: BoxFit.cover,
                  cacheWidth: 1920,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (_, _, _) => Container(color: _kNavy),
                ),
              ),
              ValueListenableBuilder<int>(
                valueListenable: _heroOverlayBucket,
                builder: (context, bucket, _) {
                  final progress = bucket / 20.0;
                  return DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          _kNavy.withValues(alpha: 0.74 + 0.10 * progress),
                          _kNavy.withValues(alpha: 0.80 + 0.10 * progress),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Tầng 2 + Tầng 3: Hero banner căn trái + dải 3 thẻ tính năng gối mép đáy Hero.
  Widget _buildHeroAndFeaturesSection(BuildContext context, double heroHeight) {
    final isMobile = MediaQuery.sizeOf(context).width < 768;
    final horizontalPad = isMobile ? 18.0 : 28.0;
    final minTopPad = isMobile ? 96.0 : 128.0;
    final topPad = _measuredHeaderHeight + 16.0 > minTopPad
        ? _measuredHeaderHeight + 16.0
        : minTopPad;
    final bottomPad = isMobile ? 72.0 : 86.0;
    final titleFontSize = isMobile ? 30.0 : 44.0;

    return Column(
      key: _heroKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: heroHeight - 54),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                horizontalPad,
                topPad,
                horizontalPad,
                bottomPad,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: _kMaxContainerWidth,
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 740),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const WebScrollReveal(
                            immediate: true,
                            delay: Duration.zero,
                            slidePx: 14,
                            child: Text(
                              'Cổng Thông Tin 2026',
                              key: ValueKey('landing-hero-eyebrow'),
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 2.0,
                                color: _kPrimaryOnDark,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          WebScrollReveal(
                            immediate: true,
                            delay: const Duration(milliseconds: 90),
                            slidePx: 18,
                            child: Text(
                              'NỀN TẢNG GIÁO DỤC TỐT HƠN\nCHO TƯƠNG LAI VỮNG BỀN',
                              key: const ValueKey('landing-hero-title'),
                              style: TextStyle(
                                fontSize: titleFontSize,
                                fontWeight: FontWeight.w800,
                                height: 1.16,
                                letterSpacing: -0.5,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          const WebScrollReveal(
                            immediate: true,
                            delay: Duration(milliseconds: 170),
                            slidePx: 14,
                            child: Text(
                              'Kết nối đồng bộ 3 cấp học Tiểu học, THCS và THPT trên một cổng thông tin duy nhất. Học bạ điện tử chuẩn Thông tư 22 & 27, điểm danh và kho học liệu số an toàn.',
                              style: TextStyle(
                                fontSize: 14.5,
                                height: 1.65,
                                color: Colors.white70,
                              ),
                            ),
                          ),
                          const SizedBox(height: 26),
                          WebScrollReveal(
                            immediate: true,
                            delay: const Duration(milliseconds: 240),
                            slidePx: 14,
                            child: ElevatedButton(
                              onPressed: () => widget.onOpenLogin(),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _kPrimary,
                                foregroundColor: Colors.white,
                                overlayColor: _kPrimaryHover,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 30,
                                  vertical: 16,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              child: const Text(
                                'ĐĂNG NHẬP',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        // Gối nền trắng ở nửa dưới dải 3 thẻ tính năng để tạo đúng hiệu ứng overlap như mẫu.
        Stack(
          children: [
            Positioned.fill(top: 64, child: Container(color: _kSurfaceWhite)),
            Padding(
              padding: EdgeInsets.fromLTRB(
                horizontalPad,
                0,
                horizontalPad,
                12,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: _kMaxContainerWidth,
                  ),
                  child: isMobile
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _EducationFeatureCard(
                              title: 'Học trực tuyến & Tại lớp',
                              description:
                                  'Lịch học linh hoạt, bài tập tương tác và tài liệu chuẩn theo từng cấp lớp.',
                              actionLabel: 'Vào cổng học sinh',
                              expandBody: false,
                              onTap: () => widget.onOpenLogin(
                                presetRole: UserRole.student,
                              ),
                            ),
                            const SizedBox(height: 16),
                            _EducationFeatureCard(
                              title: 'Quản lý & Giảng dạy số',
                              description:
                                  'Điểm danh theo buổi học, nhập điểm học bạ điện tử TT22 & TT27 nhanh chóng.',
                              actionLabel: 'Vào cổng giáo viên',
                              expandBody: false,
                              onTap: () => widget.onOpenLogin(
                                presetRole: UserRole.teacher,
                              ),
                            ),
                            const SizedBox(height: 16),
                            _EducationFeatureCard(
                              title: 'Thư viện & Kết nối gia đình',
                              description:
                                  'Sách giáo khoa điện tử lật trang cùng thông báo tức thì tới phụ huynh.',
                              actionLabel: 'Vào cổng phụ huynh',
                              expandBody: false,
                              onTap: () => widget.onOpenLogin(
                                presetRole: UserRole.parent,
                              ),
                            ),
                          ],
                        )
                      : IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: _EducationFeatureCard(
                                  title: 'Học trực tuyến & Tại lớp',
                                  description:
                                      'Lịch học linh hoạt, bài tập tương tác và tài liệu chuẩn theo từng cấp lớp.',
                                  actionLabel: 'Vào cổng học sinh',
                                  onTap: () => widget.onOpenLogin(
                                    presetRole: UserRole.student,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 24),
                              Expanded(
                                child: _EducationFeatureCard(
                                  title: 'Quản lý & Giảng dạy số',
                                  description:
                                      'Điểm danh theo buổi học, nhập điểm học bạ điện tử TT22 & TT27 nhanh chóng.',
                                  actionLabel: 'Vào cổng giáo viên',
                                  onTap: () => widget.onOpenLogin(
                                    presetRole: UserRole.teacher,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 24),
                              Expanded(
                                child: _EducationFeatureCard(
                                  title: 'Thư viện & Kết nối gia đình',
                                  description:
                                      'Sách giáo khoa điện tử lật trang cùng thông báo tức thì tới phụ huynh.',
                                  actionLabel: 'Vào cổng phụ huynh',
                                  onTap: () => widget.onOpenLogin(
                                    presetRole: UserRole.parent,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Tầng 4: Khối Chương trình & Phân hệ nổi bật (tiêu đề giữa + 4 thẻ).
  Widget _buildProgramsSection(BuildContext context) {
    final cards = [
      (
        image: 'images/bg_students.jpg',
        statLeft: '1.240 HS',
        statRight: '32 Lớp',
        badge: 'Cấp 1–3',
        title: 'Hồ sơ Học sinh',
        desc:
            'Theo dõi thời khóa biểu, bài tập về nhà, điểm kiểm tra và học bạ trực tuyến từng học kỳ.',
        role: UserRole.student,
      ),
      (
        image: 'images/bg_classroom.jpg',
        statLeft: '86 GV',
        statRight: '14 Tổ CM',
        badge: 'Giảng dạy',
        title: 'Đội ngũ Giáo viên',
        desc:
            'Soạn bài tập, chấm điểm nhanh, điểm danh lớp phụ trách và duyệt đơn xin nghỉ phép.',
        role: UserRole.teacher,
      ),
      (
        image: 'images/bg_school_yard.jpg',
        statLeft: '2.400 PH',
        statRight: '24/7',
        badge: 'Đồng hành',
        title: 'Phụ huynh & Gia đình',
        desc:
            'Nắm bắt chuyên cần, học phí, đánh giá rèn luyện và thông báo họp phụ huynh tức thì.',
        role: UserRole.parent,
      ),
      (
        image: 'images/school.jpg',
        statLeft: '120+ Sách',
        statRight: '3 Cấp',
        badge: 'Học liệu số',
        title: 'Thư viện SGK tương tác',
        desc:
            'Kho sách giáo khoa số hóa lật trang 2 mặt rõ nét phục vụ tra cứu và tự học mọi lúc.',
        role: UserRole.student,
      ),
    ];

    return Container(
      key: _programsKey,
      width: double.infinity,
      color: _kSurfaceWhite,
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 84),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _kMaxContainerWidth),
          child: Column(
            children: [
              const _SectionCenteredTitle(
                title: 'Phân hệ & Chương trình Nổi bật',
                subtitle:
                    'Không gian số chuyên biệt cho học sinh, giáo viên và phụ huynh trong toàn trường.',
              ),
              const SizedBox(height: 44),
              LayoutBuilder(
                builder: (context, constraints) {
                  final cols = constraints.maxWidth >= 1020 ? 4 : 2;
                  const gap = 24.0;
                  final itemWidth =
                      (constraints.maxWidth - gap * (cols - 1)) / cols;
                  return Wrap(
                    spacing: gap,
                    runSpacing: 28,
                    children: [
                      for (var i = 0; i < cards.length; i++)
                        SizedBox(
                          width: itemWidth,
                          child: WebScrollReveal(
                            scrollController: _scrollController,
                            delay: Duration(milliseconds: i * 80),
                            child: _ProgramShowcaseCard(
                              imagePath: cards[i].image,
                              statLeft: cards[i].statLeft,
                              statRight: cards[i].statRight,
                              badge: cards[i].badge,
                              title: cards[i].title,
                              description: cards[i].desc,
                              onTap: () =>
                                  widget.onOpenLogin(presetRole: cards[i].role),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Tầng 5: Banner Split nền tối kèm 2 điểm nhấn trái + form đăng ký tư vấn phải.
  Widget _buildConsultSplitSection(BuildContext context) {
    return Container(
      key: _consultKey,
      width: double.infinity,
      color: _kNavy,
      child: Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: Image.asset(
                'images/bg_campus.jpg',
                fit: BoxFit.cover,
                cacheWidth: 1080,
                filterQuality: FilterQuality.low,
                color: Colors.white.withValues(alpha: 0.24),
                colorBlendMode: BlendMode.modulate,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: MediaQuery.sizeOf(context).width < 768 ? 18 : 28,
              vertical: MediaQuery.sizeOf(context).width < 768 ? 52 : 76,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: _kMaxContainerWidth,
                ),
                child: Builder(
                  builder: (context) {
                    final isStacked = MediaQuery.sizeOf(context).width < 768;
                    final infoColumn = WebScrollReveal(
                      scrollController: _scrollController,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Đồng hành cùng nhà trường\ntrong năm học 2026–2027',
                            style: TextStyle(
                              fontSize: isStacked ? 26 : 32,
                              fontWeight: FontWeight.w800,
                              height: 1.25,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Hệ thống học bạ số và cổng thông tin liên lạc giúp nhà trường, giáo viên và gia đình theo dõi sát sao tiến độ học tập của từng học sinh theo quy chuẩn Bộ GD&ĐT.',
                            style: TextStyle(
                              fontSize: 14.5,
                              height: 1.65,
                              color: Colors.white70,
                            ),
                          ),
                          const SizedBox(height: 30),
                          if (isStacked)
                            const Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _DarkFeatureHighlight(
                                  icon: Icons.school_outlined,
                                  title: 'Giáo viên tận tâm',
                                  body:
                                      'Đội ngũ giáo viên chuẩn sư phạm theo dõi, phản hồi bài làm chi tiết mỗi ngày.',
                                ),
                                SizedBox(height: 20),
                                _DarkFeatureHighlight(
                                  icon: Icons.verified_outlined,
                                  title: 'Học bạ chuẩn TT22 & TT27',
                                  body:
                                      'Lưu trữ minh bạch điểm số, nhận xét năng lực phẩm chất và phiếu báo học kỳ.',
                                ),
                              ],
                            )
                          else
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: const [
                                Expanded(
                                  child: _DarkFeatureHighlight(
                                    icon: Icons.school_outlined,
                                    title: 'Giáo viên tận tâm',
                                    body:
                                        'Đội ngũ giáo viên chuẩn sư phạm theo dõi, phản hồi bài làm chi tiết mỗi ngày.',
                                  ),
                                ),
                                SizedBox(width: 24),
                                Expanded(
                                  child: _DarkFeatureHighlight(
                                    icon: Icons.verified_outlined,
                                    title: 'Học bạ chuẩn TT22 & TT27',
                                    body:
                                        'Lưu trữ minh bạch điểm số, nhận xét năng lực phẩm chất và phiếu báo học kỳ.',
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    );
                    final formCard = Container(
                      padding: EdgeInsets.all(isStacked ? 22 : 30),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.16),
                        ),
                        borderRadius: BorderRadius.circular(2),
                      ),
                      child: Form(
                        key: _consultFormKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Đăng ký tư vấn & Hỗ trợ',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 20),
                            _ConsultInputField(
                              controller: _consultNameCtrl,
                              hintText: 'Họ và tên phụ huynh / học sinh',
                              validator: (v) =>
                                  (v == null || v.trim().isEmpty)
                                  ? 'Vui lòng nhập họ tên'
                                  : null,
                            ),
                            const SizedBox(height: 10),
                            _ConsultInputField(
                              controller: _consultPhoneCtrl,
                              hintText: 'Số điện thoại liên hệ',
                              keyboardType: TextInputType.phone,
                            ),
                            const SizedBox(height: 10),
                            _ConsultInputField(
                              controller: _consultEmailCtrl,
                              hintText: 'Địa chỉ Email',
                              keyboardType: TextInputType.emailAddress,
                            ),
                            const SizedBox(height: 10),
                            DropdownButtonFormField<String>(
                              initialValue: _selectedConsultLevel,
                              isExpanded: true,
                              dropdownColor: _kNavySurface,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                              ),
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: Colors.white.withValues(
                                  alpha: 0.96,
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(2),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                              selectedItemBuilder: (_) => const [
                                Text(
                                  'Tiểu học',
                                  style: TextStyle(
                                    color: _kTextDark,
                                    fontSize: 13.5,
                                  ),
                                ),
                                Text(
                                  'THCS',
                                  style: TextStyle(
                                    color: _kTextDark,
                                    fontSize: 13.5,
                                  ),
                                ),
                                Text(
                                  'THPT',
                                  style: TextStyle(
                                    color: _kTextDark,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ],
                              items: const [
                                DropdownMenuItem(
                                  value: 'Tiểu học',
                                  child: Text('Cấp Tiểu học'),
                                ),
                                DropdownMenuItem(
                                  value: 'THCS',
                                  child: Text('Cấp THCS'),
                                ),
                                DropdownMenuItem(
                                  value: 'THPT',
                                  child: Text('Cấp THPT'),
                                ),
                              ],
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedConsultLevel = val);
                                }
                              },
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton(
                              onPressed: _submitConsultForm,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _kPrimary,
                                foregroundColor: Colors.white,
                                overlayColor: _kPrimaryHover,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              child: const Text(
                                'GỬI YÊU CẦU',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ),
                            if (_consultFeedback != null) ...[
                              const SizedBox(height: 10),
                              Text(
                                _consultFeedback!,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: Color(0xFFA7F3D0),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                    if (isStacked) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          infoColumn,
                          const SizedBox(height: 28),
                          formCard,
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(flex: 7, child: infoColumn),
                        const SizedBox(width: 44),
                        Expanded(flex: 5, child: formCard),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Tầng 6: Hoạt động & Sự kiện nhà trường (tiêu đề giữa + 2 thẻ chia đôi 50/50).
  Widget _buildEventsSection(BuildContext context) {
    return Container(
      key: _eventsKey,
      width: double.infinity,
      color: _kSurfaceWhite,
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 84),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _kMaxContainerWidth),
          child: Column(
            children: [
              const _SectionCenteredTitle(
                title: 'Sự kiện & Hoạt động Nhà trường',
                subtitle:
                    'Ngày hội trải nghiệm, họp phụ huynh và hội thảo học đường dành cho học sinh.',
              ),
              const SizedBox(height: 44),
              MediaQuery.sizeOf(context).width < 768
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        WebScrollReveal(
                          scrollController: _scrollController,
                          child: _EventSplitCard(
                            imagePath: 'images/bg_hallway.jpg',
                            date: '15 Tháng 09, 2026',
                            title: 'Ngày hội Định hướng Học sinh đầu cấp',
                            description:
                                'Tham quan cơ sở vật chất, gặp gỡ giáo viên chủ nhiệm và làm quen tài khoản cổng trường.',
                            onTap: () => widget.onOpenLogin(),
                          ),
                        ),
                        const SizedBox(height: 28),
                        WebScrollReveal(
                          scrollController: _scrollController,
                          delay: const Duration(milliseconds: 90),
                          child: _EventSplitCard(
                            imagePath: 'images/bg_study_desk.jpg',
                            date: '20 Tháng 11, 2026',
                            title: 'Tuần lễ Học liệu số & Trải nghiệm STEM',
                            description:
                                'Trưng bày sản phẩm học tập sáng tạo và giới thiệu thư viện sách giáo khoa tương tác.',
                            onTap: () => widget.onOpenLogin(),
                          ),
                        ),
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: WebScrollReveal(
                            scrollController: _scrollController,
                            child: _EventSplitCard(
                              imagePath: 'images/bg_hallway.jpg',
                              date: '15 Tháng 09, 2026',
                              title: 'Ngày hội Định hướng Học sinh đầu cấp',
                              description:
                                  'Tham quan cơ sở vật chất, gặp gỡ giáo viên chủ nhiệm và làm quen tài khoản cổng trường.',
                              onTap: () => widget.onOpenLogin(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 28),
                        Expanded(
                          child: WebScrollReveal(
                            scrollController: _scrollController,
                            delay: const Duration(milliseconds: 90),
                            child: _EventSplitCard(
                              imagePath: 'images/bg_study_desk.jpg',
                              date: '20 Tháng 11, 2026',
                              title: 'Tuần lễ Học liệu số & Trải nghiệm STEM',
                              description:
                                  'Trưng bày sản phẩm học tập sáng tạo và giới thiệu thư viện sách giáo khoa tương tác.',
                              onTap: () => widget.onOpenLogin(),
                            ),
                          ),
                        ),
                      ],
                    ),
            ],
          ),
        ),
      ),
    );
  }

  /// Tầng 7: Dải Đánh giá / Cảm nhận (nền #F9F9FF + 2 cột song song).
  Widget _buildTestimonialsSection(BuildContext context) {
    return Container(
      width: double.infinity,
      color: _kSurfaceSoft,
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 76),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _kMaxContainerWidth),
          child: MediaQuery.sizeOf(context).width < 768
              ? const Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _ReviewCard(
                      author: 'Chị Nguyễn Minh Tâm · Phụ huynh khối Tiểu học',
                      stars: 5,
                      quote:
                          'Hằng ngày gia đình xem được lịch học, điểm chuyên cần và nhận xét của cô giáo ngay trên cổng thông tin, rất an tâm khi đồng hành cùng con.',
                    ),
                    SizedBox(height: 24),
                    _ReviewCard(
                      author: 'Thầy Trần Quốc Bảo · Tổ trưởng chuyên môn THCS',
                      stars: 5,
                      quote:
                          'Việc giao bài tập trực tuyến, điểm danh theo tiết và tổng hợp học bạ Thông tư 22 & 27 giúp giáo viên tiết kiệm nhiều thời gian tổng hợp.',
                    ),
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Expanded(
                      child: _ReviewCard(
                        author: 'Chị Nguyễn Minh Tâm · Phụ huynh khối Tiểu học',
                        stars: 5,
                        quote:
                            'Hằng ngày gia đình xem được lịch học, điểm chuyên cần và nhận xét của cô giáo ngay trên cổng thông tin, rất an tâm khi đồng hành cùng con.',
                      ),
                    ),
                    SizedBox(width: 32),
                    Expanded(
                      child: _ReviewCard(
                        author: 'Thầy Trần Quốc Bảo · Tổ trưởng chuyên môn THCS',
                        stars: 5,
                        quote:
                            'Việc giao bài tập trực tuyến, điểm danh theo tiết và tổng hợp học bạ Thông tư 22 & 27 giúp giáo viên tiết kiệm nhiều thời gian tổng hợp.',
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  /// Tầng 8: Banner CTA giữa trang nền tối căn giữa.
  Widget _buildMidPageCtaSection(BuildContext context) {
    return Container(
      width: double.infinity,
      color: _kNavy,
      child: Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: Image.asset(
                'images/bg_hallway.jpg',
                fit: BoxFit.cover,
                cacheWidth: 1080,
                filterQuality: FilterQuality.low,
                color: Colors.white.withValues(alpha: 0.25),
                colorBlendMode: BlendMode.modulate,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 76),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 700),
                child: WebScrollReveal(
                  scrollController: _scrollController,
                  child: Column(
                    children: [
                      const Text(
                        'Đồng hành Giáo dục Số toàn trường',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Hệ thống sẵn sàng hỗ trợ học sinh, giáo viên và phụ huynh kích hoạt tài khoản, tra cứu thời khóa biểu và xác thực OTP nhanh chóng.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14.5,
                          height: 1.65,
                          color: Colors.white70,
                        ),
                      ),
                      const SizedBox(height: 24),
                      OutlinedButton(
                        onPressed: () => _showSupportDialog(context),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: _kTextDark,
                          side: const BorderSide(color: Colors.white),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 26,
                            vertical: 14,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        child: const Text(
                          'Hướng dẫn đăng nhập & OTP',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Tầng 9: Tin tức & Góc học tập (tiêu đề giữa + lưới 4 cột).
  Widget _buildNewsSection(BuildContext context) {
    final posts = [
      (
        image: 'images/bg_study_desk.jpg',
        meta: '12 Th10, 2026 | Ban biên tập',
        title: 'Xây dựng thói quen tự học hiệu quả tại nhà',
        summary:
            'Chia nhỏ thời gian ôn tập theo từng môn giúp học sinh ghi nhớ kiến thức bền vững hơn.',
      ),
      (
        image: 'images/school_bg.jpg',
        meta: '28 Th09, 2026 | Tổ chuyên môn',
        title: 'Điểm mới trong đánh giá học bạ điện tử',
        summary:
            'Hướng dẫn cách xem nhận xét quá trình và đánh giá định kỳ chuẩn Thông tư 22 & 27.',
      ),
      (
        image: 'images/bg_students.jpg',
        meta: '14 Th09, 2026 | Công tác học sinh',
        title: '5 kỹ năng khai thác thư viện SGK tương tác',
        summary:
            'Sử dụng chế độ đọc lật trang và ghi chú nhanh để chuẩn bị bài trước khi đến lớp.',
      ),
      (
        image: 'images/bg_campus.jpg',
        meta: '02 Th09, 2026 | Văn phòng trường',
        title: 'Lịch tập huấn sử dụng cổng thông tin đầu năm',
        summary:
            'Phụ huynh và học sinh khối đầu cấp có thể kích hoạt tài khoản trực tiếp qua số điện thoại.',
      ),
    ];

    return Container(
      key: _newsKey,
      width: double.infinity,
      color: _kSurfaceWhite,
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 84),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _kMaxContainerWidth),
          child: Column(
            children: [
              const _SectionCenteredTitle(
                title: 'Tin tức & Góc học tập',
                subtitle:
                    'Cập nhật thông báo chuyên môn, mẹo học tập và hoạt động nổi bật trong nhà trường.',
              ),
              const SizedBox(height: 44),
              LayoutBuilder(
                builder: (context, constraints) {
                  final cols = constraints.maxWidth >= 1020 ? 4 : 2;
                  const gap = 22.0;
                  final itemWidth =
                      (constraints.maxWidth - gap * (cols - 1)) / cols;
                  return Wrap(
                    spacing: gap,
                    runSpacing: 28,
                    children: [
                      for (var i = 0; i < posts.length; i++)
                        SizedBox(
                          width: itemWidth,
                          child: WebScrollReveal(
                            scrollController: _scrollController,
                            delay: Duration(milliseconds: i * 70),
                            child: _NewsPostCard(
                              imagePath: posts[i].image,
                              meta: posts[i].meta,
                              title: posts[i].title,
                              summary: posts[i].summary,
                              onTap: () => _showArticlePreview(
                                context,
                                title: posts[i].title,
                                meta: posts[i].meta,
                                summary: posts[i].summary,
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Tầng 10: Dải CTA phụ ngang toàn chiều rộng nền cam nhấn.
  Widget _buildSecondaryCtaRibbon(BuildContext context) {
    final isMobile = MediaQuery.sizeOf(context).width < 768;
    final ctaButton = ElevatedButton(
      onPressed: () => widget.onOpenLogin(),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: _kTextDark,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(2)),
      ),
      child: const Text(
        'VÀO CỔNG ĐĂNG NHẬP',
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
        ),
      ),
    );
    return Container(
      width: double.infinity,
      color: _kPrimary,
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 18 : 28,
        vertical: 34,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _kMaxContainerWidth),
          child: isMobile
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Sẵn sàng truy cập Cổng Thông Tin Giáo dục Đại Việt?',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 18),
                    ctaButton,
                  ],
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'Sẵn sàng truy cập Cổng Thông Tin Giáo dục Đại Việt?',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 24),
                    ctaButton,
                  ],
                ),
        ),
      ),
    );
  }

  /// Tầng 11: Footer nền tối Navy 5 cột (2+2+2+2+4) + hàng đáy bản quyền.
  Widget _buildFooterSection(BuildContext context) {
    final linkColumns = <Widget>[
      _FooterLinkColumn(
        title: 'Cổng chức năng',
        links: [
          _FooterLinkItem(
            label: 'Học sinh',
            onTap: () => widget.onOpenLogin(presetRole: UserRole.student),
          ),
          _FooterLinkItem(
            label: 'Giáo viên',
            onTap: () => widget.onOpenLogin(presetRole: UserRole.teacher),
          ),
          _FooterLinkItem(
            label: 'Phụ huynh',
            onTap: () => widget.onOpenLogin(presetRole: UserRole.parent),
          ),
          _FooterLinkItem(
            label: 'Quản trị viên',
            onTap: () => widget.onOpenLogin(presetRole: UserRole.admin),
          ),
        ],
      ),
      _FooterLinkColumn(
        title: 'Liên kết nhanh',
        links: [
          _FooterLinkItem(
            label: 'Về trang đầu',
            onTap: () => _scrollToSection(_heroKey),
          ),
          _FooterLinkItem(
            label: 'Chương trình đào tạo',
            onTap: () => _scrollToSection(_programsKey),
          ),
          _FooterLinkItem(
            label: 'Sự kiện nổi bật',
            onTap: () => _scrollToSection(_eventsKey),
          ),
          _FooterLinkItem(
            label: 'Tin tức học đường',
            onTap: () => _scrollToSection(_newsKey),
          ),
        ],
      ),
      _FooterLinkColumn(
        title: 'Học tập & Hệ thống',
        links: [
          _FooterLinkItem(
            label: 'Cấp Tiểu học',
            onTap: () => _scrollToSection(_programsKey),
          ),
          _FooterLinkItem(
            label: 'Cấp THCS',
            onTap: () => _scrollToSection(_programsKey),
          ),
          _FooterLinkItem(
            label: 'Cấp THPT',
            onTap: () => _scrollToSection(_programsKey),
          ),
          _FooterLinkItem(
            label: 'Đăng ký tư vấn',
            onTap: () => _scrollToSection(_consultKey),
          ),
        ],
      ),
      _FooterLinkColumn(
        title: 'Hỗ trợ',
        links: [
          _FooterLinkItem(
            label: 'Hướng dẫn OTP',
            onTap: () => _showSupportDialog(context),
          ),
          _FooterLinkItem(
            label: '(024) 3888 6688',
            onTap: () => _showSupportDialog(context),
          ),
          _FooterLinkItem(
            label: 'lienhe@daiviet.edu.vn',
            onTap: () => _showSupportDialog(context),
          ),
          _FooterLinkItem(
            label: 'Văn phòng Hà Nội',
            onTap: () => _showSupportDialog(context),
          ),
        ],
      ),
    ];

    final newsletterColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Nhận bản tin trường học',
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Nhận lịch khai giảng, thông báo tuyển sinh và học liệu mới.',
          style: TextStyle(fontSize: 13.5, height: 1.5, color: Colors.white60),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 42,
                child: TextField(
                  controller: _newsletterEmailCtrl,
                  style: const TextStyle(color: _kTextDark, fontSize: 13.5),
                  decoration: InputDecoration(
                    hintText: 'Nhập địa chỉ Email',
                    hintStyle: const TextStyle(color: _kTextBody, fontSize: 13),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(2),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              width: 44,
              height: 42,
              child: ElevatedButton(
                onPressed: _submitNewsletter,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _kPrimary,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.zero,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                child: const Icon(Icons.arrow_forward_rounded, size: 18),
              ),
            ),
          ],
        ),
        if (_newsletterFeedback != null) ...[
          const SizedBox(height: 8),
          Text(
            _newsletterFeedback!,
            style: const TextStyle(fontSize: 12, color: Colors.white70),
          ),
        ],
      ],
    );

    return Container(
      key: _contactKey,
      width: double.infinity,
      color: _kNavy,
      padding: const EdgeInsets.fromLTRB(28, 68, 28, 36),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _kMaxContainerWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth >= 1040) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < linkColumns.length; i++) ...[
                          if (i > 0) const SizedBox(width: 18),
                          Expanded(flex: 2, child: linkColumns[i]),
                        ],
                        const SizedBox(width: 24),
                        Expanded(flex: 4, child: newsletterColumn),
                      ],
                    );
                  }
                  if (MediaQuery.sizeOf(context).width < 640) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: linkColumns[0]),
                            const SizedBox(width: 18),
                            Expanded(child: linkColumns[1]),
                          ],
                        ),
                        const SizedBox(height: 24),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: linkColumns[2]),
                            const SizedBox(width: 18),
                            Expanded(child: linkColumns[3]),
                          ],
                        ),
                        const SizedBox(height: 28),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 460),
                          child: newsletterColumn,
                        ),
                      ],
                    );
                  }
                  // 640–1039px (gồm cả dải 640–767px): 4 cột link 1 hàng + form bản tin phía dưới.
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var i = 0; i < linkColumns.length; i++) ...[
                            if (i > 0) const SizedBox(width: 18),
                            Expanded(child: linkColumns[i]),
                          ],
                        ],
                      ),
                      const SizedBox(height: 28),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 460),
                        child: newsletterColumn,
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 44),
              Container(height: 1, color: Colors.white.withValues(alpha: 0.10)),
              const SizedBox(height: 22),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: 16),
                      child: Text(
                        '© 2026 Hệ thống Giáo dục Đại Việt • Cổng Thông Tin & Học Bạ Điện Tử.',
                        style: TextStyle(fontSize: 12.5, color: Colors.white60),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _FooterIconChip(
                        icon: Icons.support_agent_rounded,
                        tooltip: 'Hướng dẫn đăng nhập & OTP',
                        onTap: () => _showSupportDialog(context),
                      ),
                      const SizedBox(width: 8),
                      _FooterIconChip(
                        icon: Icons.login_rounded,
                        tooltip: 'Mở cổng đăng nhập',
                        onTap: () => widget.onOpenLogin(),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showArticlePreview(
    BuildContext context, {
    required String title,
    required String meta,
    required String summary,
  }) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: _kTextDark,
          ),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                meta,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _kPrimary,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                summary,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.6,
                  color: _kTextBody,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  void _showSupportDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Hướng dẫn đăng nhập & Hỗ trợ',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: _kTextDark,
          ),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '• Học sinh & Giáo viên: Nhập mã tài khoản và mật khẩu do Nhà trường cấp.',
                style: TextStyle(fontSize: 14, height: 1.5, color: _kTextBody),
              ),
              SizedBox(height: 8),
              Text(
                '• Phụ huynh: Đăng nhập bằng số điện thoại đã đăng ký hoặc dùng chức năng "Quên mật khẩu?" để nhận OTP.',
                style: TextStyle(fontSize: 14, height: 1.5, color: _kTextBody),
              ),
              SizedBox(height: 8),
              Text(
                '• Học sinh đăng nhập lần đầu cần cập nhật mật khẩu mới trước khi vào trang học tập.',
                style: TextStyle(fontSize: 14, height: 1.5, color: _kTextBody),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }
}

class _TopLevelTag extends StatelessWidget {
  final String label;

  const _TopLevelTag({required this.label});

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: Colors.white70,
      ),
    );
  }
}

class _HeaderNavItem extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _HeaderNavItem({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return WebHoverBuilder(
      cursor: SystemMouseCursors.click,
      builder: (context, isHovered) => TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          foregroundColor: isHovered
              ? _WebPortalLandingState._kPrimaryOnDark
              : Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

class _SectionCenteredTitle extends StatelessWidget {
  final String title;
  final String subtitle;

  const _SectionCenteredTitle({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 660),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w800,
              color: _WebPortalLandingState._kTextDark,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14.5,
              height: 1.5,
              color: _WebPortalLandingState._kTextBody,
            ),
          ),
        ],
      ),
    );
  }
}

class _EducationFeatureCard extends StatelessWidget {
  final String title;
  final String description;
  final String actionLabel;
  final VoidCallback onTap;
  final bool expandBody;

  const _EducationFeatureCard({
    required this.title,
    required this.description,
    required this.actionLabel,
    required this.onTap,
    this.expandBody = true,
  });

  @override
  Widget build(BuildContext context) {
    return WebHoverBuilder(
      cursor: SystemMouseCursors.click,
      builder: (context, isHovered) {
        final bodyContent = Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisAlignment: expandBody
                ? MainAxisAlignment.spaceBetween
                : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                description,
                style: const TextStyle(
                  fontSize: 13.5,
                  height: 1.6,
                  color: _WebPortalLandingState._kTextBody,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  actionLabel,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: isHovered
                        ? _WebPortalLandingState._kPrimary
                        : _WebPortalLandingState._kTextDark,
                  ),
                ),
              ),
            ],
          ),
        );
        return InkWell(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              color: _WebPortalLandingState._kSurfaceWhite,
              borderRadius: BorderRadius.circular(2),
              border: Border.all(color: _WebPortalLandingState._kBorder),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: isHovered ? 0.14 : 0.08,
                  ),
                  blurRadius: isHovered ? 24 : 16,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 18,
                  ),
                  color: isHovered
                      ? _WebPortalLandingState._kPrimary
                      : _WebPortalLandingState._kNavySurface,
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                if (expandBody) Expanded(child: bodyContent) else bodyContent,
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ProgramShowcaseCard extends StatelessWidget {
  final String imagePath;
  final String statLeft;
  final String statRight;
  final String badge;
  final String title;
  final String description;
  final VoidCallback onTap;

  const _ProgramShowcaseCard({
    required this.imagePath,
    required this.statLeft,
    required this.statRight,
    required this.badge,
    required this.title,
    required this.description,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return WebHoverBuilder(
      cursor: SystemMouseCursors.click,
      builder: (context, isHovered) => InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1.35,
              child: ClipRect(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AnimatedScale(
                      scale: isHovered ? 1.05 : 1.0,
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      child: Image.asset(
                        imagePath,
                        fit: BoxFit.cover,
                        cacheWidth: _resolveCardCacheWidth(imagePath),
                        filterQuality: FilterQuality.medium,
                        errorBuilder: (_, _, _) => Container(
                          color: _WebPortalLandingState._kNavySurface,
                          child: const Icon(
                            Icons.photo_outlined,
                            color: Colors.white54,
                            size: 36,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.78),
                              Colors.transparent,
                            ],
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.people_outline,
                                    size: 13,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      '$statLeft · $statRight',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              badge,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _WebPortalLandingState._kPrimaryOnDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                color: isHovered
                    ? _WebPortalLandingState._kPrimary
                    : _WebPortalLandingState._kTextDark,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.55,
                color: _WebPortalLandingState._kTextBody,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DarkFeatureHighlight extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;

  const _DarkFeatureHighlight({
    required this.icon,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 26, color: _WebPortalLandingState._kPrimaryOnDark),
        const SizedBox(height: 10),
        Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          body,
          style: const TextStyle(
            fontSize: 13.5,
            height: 1.55,
            color: Colors.white70,
          ),
        ),
      ],
    );
  }
}

class _ConsultInputField extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;

  const _ConsultInputField({
    required this.controller,
    required this.hintText,
    this.keyboardType,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      validator: validator,
      style: const TextStyle(
        color: _WebPortalLandingState._kTextDark,
        fontSize: 13.5,
      ),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: const TextStyle(
          color: _WebPortalLandingState._kTextBody,
          fontSize: 13,
        ),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.96),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(2),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

class _EventSplitCard extends StatelessWidget {
  final String imagePath;
  final String date;
  final String title;
  final String description;
  final VoidCallback onTap;

  const _EventSplitCard({
    required this.imagePath,
    required this.date,
    required this.title,
    required this.description,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isCompact = MediaQuery.sizeOf(context).width < 768;
    return WebHoverBuilder(
      cursor: SystemMouseCursors.click,
      builder: (context, isHovered) => InkWell(
        onTap: onTap,
        child: isCompact
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AspectRatio(
                    aspectRatio: 1.18,
                    child: ClipRect(
                      child: AnimatedScale(
                        scale: isHovered ? 1.04 : 1.0,
                        duration: const Duration(milliseconds: 220),
                        child: Image.asset(
                          imagePath,
                          fit: BoxFit.cover,
                          cacheWidth: _resolveCardCacheWidth(imagePath),
                          filterQuality: FilterQuality.medium,
                          errorBuilder: (_, _, _) => Container(
                            color: _WebPortalLandingState._kSurfaceSoft,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    date,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: _WebPortalLandingState._kTextBody,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                      color: isHovered
                          ? _WebPortalLandingState._kPrimary
                          : _WebPortalLandingState._kTextDark,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    description,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 1.6,
                      color: _WebPortalLandingState._kTextBody,
                    ),
                  ),
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: 1.18,
                      child: ClipRect(
                        child: AnimatedScale(
                          scale: isHovered ? 1.04 : 1.0,
                          duration: const Duration(milliseconds: 220),
                          child: Image.asset(
                            imagePath,
                            fit: BoxFit.cover,
                            cacheWidth: _resolveCardCacheWidth(imagePath),
                            filterQuality: FilterQuality.medium,
                            errorBuilder: (_, _, _) => Container(
                              color: _WebPortalLandingState._kSurfaceSoft,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 22),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          date,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _WebPortalLandingState._kTextBody,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            height: 1.3,
                            color: isHovered
                                ? _WebPortalLandingState._kPrimary
                                : _WebPortalLandingState._kTextDark,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          description,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            height: 1.6,
                            color: _WebPortalLandingState._kTextBody,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  final String author;
  final int stars;
  final String quote;

  const _ReviewCard({
    required this.author,
    required this.stars,
    required this.quote,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 6,
          children: [
            Text(
              author,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: _WebPortalLandingState._kTextDark,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 5; i++)
                  Icon(
                    Icons.star_rounded,
                    size: 16,
                    color: i < stars
                        ? _WebPortalLandingState._kStarAmber
                        : const Color(0xFFD1D5DB),
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          quote,
          style: const TextStyle(
            fontSize: 14,
            height: 1.65,
            color: _WebPortalLandingState._kTextBody,
          ),
        ),
      ],
    );
  }
}

class _NewsPostCard extends StatelessWidget {
  final String imagePath;
  final String meta;
  final String title;
  final String summary;
  final VoidCallback onTap;

  const _NewsPostCard({
    required this.imagePath,
    required this.meta,
    required this.title,
    required this.summary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return WebHoverBuilder(
      cursor: SystemMouseCursors.click,
      builder: (context, isHovered) => InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1.45,
              child: ClipRect(
                child: AnimatedScale(
                  scale: isHovered ? 1.05 : 1.0,
                  duration: const Duration(milliseconds: 220),
                  child: Image.asset(
                    imagePath,
                    fit: BoxFit.cover,
                    cacheWidth: _resolveCardCacheWidth(imagePath),
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (_, _, _) =>
                        Container(color: _WebPortalLandingState._kSurfaceSoft),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              meta,
              style: const TextStyle(
                fontSize: 12,
                color: _WebPortalLandingState._kTextBody,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                height: 1.35,
                color: isHovered
                    ? _WebPortalLandingState._kPrimary
                    : _WebPortalLandingState._kTextDark,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              summary,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.55,
                color: _WebPortalLandingState._kTextBody,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Chi tiết',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: isHovered
                        ? _WebPortalLandingState._kPrimary
                        : _WebPortalLandingState._kTextDark,
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  Icons.arrow_forward_rounded,
                  size: 15,
                  color: isHovered
                      ? _WebPortalLandingState._kPrimary
                      : _WebPortalLandingState._kTextDark,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FooterLinkItem {
  final String label;
  final VoidCallback onTap;

  const _FooterLinkItem({required this.label, required this.onTap});
}

class _FooterLinkColumn extends StatelessWidget {
  final String title;
  final List<_FooterLinkItem> links;

  const _FooterLinkColumn({required this.title, required this.links});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 14),
        for (final item in links)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              onTap: item.onTap,
              child: Text(
                item.label,
                style: const TextStyle(fontSize: 13.5, color: Colors.white60),
              ),
            ),
          ),
      ],
    );
  }
}

/// Thanh tiện ích phía trên menu chính.
class _HeaderTopBar extends StatelessWidget {
  final VoidCallback onNewsTap;
  final VoidCallback onHelpTap;

  const _HeaderTopBar({required this.onNewsTap, required this.onHelpTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 8),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0x24FFFFFF))),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: _WebPortalLandingState._kMaxContainerWidth,
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 20,
            runSpacing: 10,
            children: [
              const Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 14,
                children: [
                  _TopLevelTag(label: 'Tiểu học'),
                  _TopLevelTag(label: 'THCS'),
                  _TopLevelTag(label: 'THPT'),
                ],
              ),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 16,
                runSpacing: 8,
                children: [
                  const _HeaderContactItem(
                    icon: Icons.phone_outlined,
                    label: '(024) 3888 6688',
                  ),
                  const _HeaderContactItem(
                    icon: Icons.mail_outline,
                    label: 'lienhe@daiviet.edu.vn',
                  ),
                  _HeaderUtilityLink(
                    icon: Icons.newspaper_outlined,
                    label: 'Tin tức',
                    onTap: onNewsTap,
                  ),
                  _HeaderUtilityLink(
                    icon: Icons.help_outline_rounded,
                    label: 'Trợ giúp',
                    onTap: onHelpTap,
                  ),
                  const _HeaderUtilityLink(
                    icon: Icons.language_rounded,
                    label: 'VI',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderContactItem extends StatelessWidget {
  final IconData icon;
  final String label;

  const _HeaderContactItem({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: _WebPortalLandingState._kPrimaryOnDark),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: Colors.white70,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _HeaderUtilityLink extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const _HeaderUtilityLink({
    required this.icon,
    required this.label,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: Colors.white70),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: Colors.white70,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
    if (onTap == null) return content;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: content,
      ),
    );
  }
}

/// Dùng chung một khóa ResizeImage (1080 px) cho các ảnh xuất hiện ở cả banner lẫn card
/// để tránh giữ 2 bản giải mã trong Skia và tải lặp HTTP khi tắt cache.
int _resolveCardCacheWidth(String imagePath) {
  return switch (imagePath) {
    'images/bg_campus.jpg' || 'images/bg_hallway.jpg' => 1080,
    _ => 640,
  };
}

class _FooterIconChip extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _FooterIconChip({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(2),
          ),
          child: Icon(icon, size: 17, color: Colors.white70),
        ),
      ),
    );
  }
}
