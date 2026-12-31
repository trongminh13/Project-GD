import 'dart:async';
import 'dart:ui';
import "package:ashadeep/features/student/screens/student_dashboard_screen.dart";
import "package:ashadeep/features/auth/screens/force_change_password_screen.dart";
import "package:ashadeep/features/auth/screens/forgot_password_screen.dart";
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/services/auth_service.dart';
import 'package:ashadeep/core/models/user.dart';
import 'package:ashadeep/core/widgets/app_brand_logo.dart';
import 'package:ashadeep/core/widgets/app_error_dialogs.dart';
import 'package:ashadeep/core/intro/post_login_splash_gate.dart';
import 'package:ashadeep/core/intro/server_wakeup_overlay.dart';
import 'package:ashadeep/core/widgets/app_loading_button.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/features/auth/widgets/web_portal_landing.dart';
import 'package:ashadeep/features/admin/screens/dashboard_screen.dart';
import 'package:ashadeep/features/teacher/screens/teacher_dashboard_screen.dart';
import 'package:ashadeep/features/parent/screens/parent_dashboard_screen.dart';

// Bảng màu đồng bộ thiết kế Canva DAHdA9QWnQw (White & Royal Purple #4B39B5)
const Color _kPrimaryBlue = Color(0xFF4B39B5); // Tím hoàng gia chủ đạo
const Color _kTextMain = Color(0xFF202124); // Màu chữ chính đen đậm #202124
const Color _kTextSub = Color(0xFF5F6368); // Màu chữ phụ #5F6368
const Color _kErrColor = Color(0xFFC62828); // Màu đỏ báo lỗi #C62828

class LoginScreen extends StatefulWidget {
  final AuthService? authService;

  const LoginScreen({super.key, this.authService});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _mobileFormKey = GlobalKey<FormState>();
  final _desktopFormKey = GlobalKey<FormState>();
  final _idController = TextEditingController();
  final _passwordController = TextEditingController();
  final _mobilePasswordFocusNode = FocusNode();
  final _desktopPasswordFocusNode = FocusNode();

  late final AuthService _authService = widget.authService ?? AuthService();
  bool _isLoading = false;
  bool _isPasswordVisible = false;
  bool _isLoginDialogOpen = false;
  bool _isClosingDialogForResize = false;
  bool _hasPresetRole = false;
  String? _loginErrorMessage;
  String? _loginErrorCode;
  Timer? _wakeupTicker;
  DateTime? _loginStartedAt;
  bool _isLoginCancelled = false;
  bool _didShowWakeupOverlay = false;
  Duration _wakeupElapsed = Duration.zero;
  OverlayEntry? _wakeupOverlayEntry;
  BuildContext? _dialogContext;
  void Function(VoidCallback)? _modalSetState;
  UserRole _selectedRole =
      UserRole.student; // Default: Học sinh (vai trò đầu tiên từ trái sang)

  void _updateUi(VoidCallback fn) {
    setState(fn);
    _modalSetState?.call(() {});
  }

  @override
  void initState() {
    super.initState();
    // Pre-warm máy chủ Render ngầm ngay khi mở trang đăng nhập (fire-and-forget)
    unawaited(_authService.prewarmServer());
  }

  void _stopWakeupTimer() {
    _wakeupTicker?.cancel();
    _wakeupTicker = null;
    _loginStartedAt = null;
  }

  void _showOrUpdateWakeupOverlay() {
    if (!mounted) return;
    _didShowWakeupOverlay = true;
    final entry = _wakeupOverlayEntry;
    if (entry != null) {
      entry.markNeedsBuild();
      return;
    }
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    _wakeupOverlayEntry = OverlayEntry(
      builder: (_) {
        final copy = ServerWakeupOverlay.copyForElapsed(_wakeupElapsed);
        return Stack(
          fit: StackFit.expand,
          children: [
            ServerWakeupOverlay(
              title: copy.title,
              subtitle: copy.subtitle,
              elapsed: _wakeupElapsed,
              onCancel: _cancelLogin,
            ),
          ],
        );
      },
    );
    overlay.insert(_wakeupOverlayEntry!);
  }

  void _hideWakeupOverlay() {
    _wakeupElapsed = Duration.zero;
    _wakeupOverlayEntry?.remove();
    _wakeupOverlayEntry = null;
  }

  void _cancelLogin() {
    _isLoginCancelled = true;
    _stopWakeupTimer();
    _hideWakeupOverlay();
    if (!mounted) return;
    _updateUi(() {
      _isLoading = false;
    });
  }

  @override
  void dispose() {
    _isLoginCancelled = true;
    _stopWakeupTimer();
    _hideWakeupOverlay();
    _idController.dispose();
    _passwordController.dispose();
    _mobilePasswordFocusNode.dispose();
    _desktopPasswordFocusNode.dispose();
    super.dispose();
  }

  void _handleLogin(GlobalKey<FormState> formKey) async {
    if (_isLoading) return;
    if (formKey.currentState?.validate() ?? false) {
      _loginWithPassword();
    }
  }

  void _loginWithPassword() async {
    _stopWakeupTimer();
    _hideWakeupOverlay();
    _isLoginCancelled = false;
    _didShowWakeupOverlay = false;
    _loginStartedAt = DateTime.now();
    _updateUi(() {
      _isLoading = true;
      _loginErrorMessage = null;
      _loginErrorCode = null;
    });

    _wakeupTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      final started = _loginStartedAt;
      if (!mounted || !_isLoading || _isLoginCancelled || started == null) {
        _stopWakeupTimer();
        _hideWakeupOverlay();
        return;
      }
      final elapsed = DateTime.now().difference(started);
      if (elapsed.inSeconds >= 5) {
        _wakeupElapsed = elapsed;
        _showOrUpdateWakeupOverlay();
      }
    });

    final result = await _authService.login(
      _idController.text.trim(),
      _passwordController.text,
      enableColdStartRetry: true,
      isCancelled: () => _isLoginCancelled || !mounted,
    );

    _stopWakeupTimer();
    _hideWakeupOverlay();
    if (!mounted || _isLoginCancelled || result['cancelled'] == true) {
      if (mounted) {
        _updateUi(() {
          _isLoading = false;
        });
      }
      return;
    }

    _updateUi(() {
      _isLoading = false;
    });

    _handleLoginResult(result);
  }

  void _handleLoginResult(Map<String, dynamic> result) {
    if (result['success'] == true) {
      final user = result['user'] as User;
      if (!mounted) return;

      final dCtx = _dialogContext;
      if (_isLoginDialogOpen && dCtx != null && dCtx.mounted) {
        _modalSetState = null;
        _dialogContext = null;
        _isLoginDialogOpen = false;
        Navigator.of(dCtx).pop();
      }

      // Verify role match
      if (user.role != _selectedRole) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Lưu ý: Bạn đã đăng nhập với vai trò ${_getRoleDisplayName(user.role)}.',
            ),
            backgroundColor: Colors.orange,
          ),
        );
      }

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Chào mừng, ${user.name}!')));

      if (user.mustChangePassword) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => ForceChangePasswordScreen(user: user),
          ),
        );
        return;
      }

      Widget destination;
      if (user.role == UserRole.student) {
        destination = const StudentDashboardScreen();
      } else if (user.role == UserRole.admin) {
        destination = const DashboardScreen();
      } else if (user.role == UserRole.teacher) {
        destination = TeacherDashboardScreen(
          teacherId: user.id,
          teacherName: user.name,
        );
      } else if (user.role == UserRole.parent) {
        destination = const ParentDashboardScreen();
      } else {
        return;
      }

      // Nếu người dùng đã chờ qua màn đánh thức máy chủ (>5s), vào thẳng trang chủ
      // để tránh phải xem thêm 5.9s PostLoginSplashGate.
      final nextScreen = _didShowWakeupOverlay
          ? destination
          : PostLoginSplashGate(next: destination);
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (context) => nextScreen),
      );
    } else {
      if (!mounted) return;
      if (result['locked'] == true) {
        // 423: hộp thoại chuyên biệt, không đổ vào inline banner dùng cho
        // sai thông tin thường. CTA mở hotline có sẵn của sản phẩm.
        showAccountLockedDialog(
          context,
          detailMessage: result['message']?.toString(),
        );
        return;
      }
      _updateUi(() {
        _loginErrorMessage = result['message'] ?? 'Đăng nhập không thành công';
        _loginErrorCode = result['errorCode']?.toString();
      });
    }
  }

  void _showForgotPasswordDialog() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ForgotPasswordScreen(
          initialUsername: _idController.text.trim(),
          initialRole: _selectedRole,
        ),
      ),
    );
  }

  void _openLoginDialog({UserRole? presetRole}) {
    setState(() {
      _hasPresetRole = presetRole != null;
      _loginErrorMessage = null;
      if (presetRole != null) {
        _selectedRole = presetRole;
      }
    });
    _isLoginDialogOpen = true;
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        _dialogContext = dialogContext;
        return StatefulBuilder(
          builder: (_, modalSetState) {
            _modalSetState = modalSetState;
            return Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 24,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: SingleChildScrollView(
                  child: Stack(
                    children: [
                      _buildLoginCard(
                        isDesktop: true,
                        formKey: _desktopFormKey,
                      ),
                      Positioned(
                        top: 14,
                        right: 14,
                        child: IconButton(
                          tooltip: 'Đóng',
                          color: _kTextSub,
                          style: IconButton.styleFrom(
                            backgroundColor: const Color(0xFFF1F5F9),
                          ),
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.of(dialogContext).pop(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      _modalSetState = null;
      _dialogContext = null;
      _isLoginDialogOpen = false;
      _isClosingDialogForResize = false;
    });
  }

  DateTime? _lastPressedAt;

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveWebFrame.isDesktop(context);
    final showWebLanding = ResponsiveWebFrame.isWeb || isDesktop;
    if (!showWebLanding && _isLoginDialogOpen && !_isClosingDialogForResize) {
      _isClosingDialogForResize = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final dCtx = _dialogContext;
        if (_isLoginDialogOpen && dCtx != null && dCtx.mounted) {
          Navigator.of(dCtx).pop();
        }
        _isClosingDialogForResize = false;
      });
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) async {
        if (didPop) return;
        if (_wakeupOverlayEntry != null) {
          _cancelLogin();
          return;
        }
        final now = DateTime.now();
        final maxDuration = const Duration(seconds: 2);
        final isWarning =
            _lastPressedAt == null ||
            now.difference(_lastPressedAt!) > maxDuration;

        if (isWarning) {
          _lastPressedAt = DateTime.now();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Nhấn thêm lần nữa để thoát ứng dụng'),
              duration: Duration(seconds: 2),
            ),
          );
        } else {
          const platform = MethodChannel('com.school.backend/appRetain');
          try {
            platform.invokeMethod('sendToBackground');
          } catch (e) {
            SystemNavigator.pop();
          }
        }
      },
      child: Scaffold(
        body: showWebLanding
            ? WebPortalLanding(onOpenLogin: _openLoginDialog)
            : Stack(
                children: [
                  // 1. Ảnh nền học đường với hiệu ứng Mờ nhẹ Soft Focus (2px) trong trẻo, sắc nét
                  Positioned.fill(
                    child: ClipRect(
                      child: ImageFiltered(
                        imageFilter: ImageFilter.blur(sigmaX: 2.0, sigmaY: 2.0),
                        child: Transform.scale(
                          scale:
                              1.02, // Giảm scale tối thiểu, tránh viền mờ màu trắng ở 4 góc cạnh
                          child: Image.asset(
                            'images/school.jpg',
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                Container(color: const Color(0xFFF0F4F9)),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // 2. Lớp phủ làm dịu mỏng nhẹ 8% trắng giúp ảnh trong trẻo rực rỡ và thẻ trắng nổi khối 3D
                  Positioned.fill(
                    child: Container(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  // Form đăng nhập trên nền Mobile / Tablet nhỏ
                  SafeArea(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20.0,
                            vertical: 24.0,
                          ),
                          child: _buildLoginCard(
                            isDesktop: false,
                            formKey: _mobileFormKey,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildLoginCard({
    required bool isDesktop,
    required GlobalKey<FormState> formKey,
  }) {
    final borderRadius = BorderRadius.circular(10);
    const inputBorderColor = Color(0xFFCBD5E1);
    final passwordFocusNode = formKey == _desktopFormKey
        ? _desktopPasswordFocusNode
        : _mobilePasswordFocusNode;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isDesktop ? 32.0 : 28.0,
        vertical: isDesktop ? 34.0 : 32.0,
      ),
      decoration: BoxDecoration(
        color: Colors.white, // Màu trắng 100% rõ nét, không trong suốt
        borderRadius: BorderRadius.circular(12),
        border: isDesktop
            ? Border.all(color: const Color(0xFFE2E8F0), width: 1)
            : null,
        boxShadow: [
          BoxShadow(
            color: isDesktop
                ? const Color(0xFF0F172A).withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.18),
            blurRadius: isDesktop ? 28 : 30,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Form(
        key: formKey,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header căn lề trái theo phong cách hiện đại
            Align(
              alignment: Alignment.centerLeft,
              child: AppBrandLogo(
                size: 52,
                borderRadius: BorderRadius.circular(14),
                backgroundColor: Theme.of(context).brightness == Brightness.dark
                    ? Colors.white.withValues(alpha: 0.95)
                    : _kPrimaryBlue.withValues(alpha: 0.10),
                padding: const EdgeInsets.all(6),
                fit: BoxFit.contain,
                fallbackIconColor: _kPrimaryBlue,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'GIÁO DỤC ĐẠI VIỆT',
              textAlign: TextAlign.left,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.1,
                color: _kTextSub,
              ),
            ),
            if (_hasPresetRole) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _kPrimaryBlue.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Cổng ${_getRoleDisplayName(_selectedRole)}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _kPrimaryBlue,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 4),
            const Text(
              'Đăng nhập',
              textAlign: TextAlign.left,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: _kTextMain,
              ),
            ),
            const SizedBox(height: 24),

            // Boxtext: Tên đăng nhập hoặc số điện thoại
            TextFormField(
              key: ValueKey('id_field_${_selectedRole.name}'),
              controller: _idController,
              style: const TextStyle(
                color: _kTextMain,
                fontSize: 15,
                fontWeight: FontWeight.w400,
              ),
              cursorColor: _kPrimaryBlue,
              decoration: InputDecoration(
                labelText: 'Tên đăng nhập hoặc số điện thoại',
                labelStyle: const TextStyle(
                  color: _kTextSub,
                  fontSize: 14,
                ),
                floatingLabelStyle: const TextStyle(
                  color: _kPrimaryBlue,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
                floatingLabelBehavior: FloatingLabelBehavior.auto,
                prefixIcon: const Icon(
                  Icons.person_outline,
                  color: _kTextSub,
                  size: 22,
                ),
                filled: true,
                fillColor: Colors.white,
                focusColor: Colors.white,
                hoverColor: Colors.white,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 14,
                ),
                border: OutlineInputBorder(
                  borderRadius: borderRadius,
                  borderSide: const BorderSide(
                    color: inputBorderColor,
                    width: 1.0,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: borderRadius,
                  borderSide: const BorderSide(
                    color: inputBorderColor,
                    width: 1.0,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: borderRadius,
                  borderSide: const BorderSide(
                    color: _kPrimaryBlue,
                    width: 1.8,
                  ),
                ),
                errorBorder: OutlineInputBorder(
                  borderRadius: borderRadius,
                  borderSide: const BorderSide(
                    color: _kErrColor,
                    width: 1.0,
                  ),
                ),
                focusedErrorBorder: OutlineInputBorder(
                  borderRadius: borderRadius,
                  borderSide: const BorderSide(
                    color: _kErrColor,
                    width: 1.8,
                  ),
                ),
                errorStyle: const TextStyle(
                  color: _kErrColor,
                  fontSize: 12,
                ),
              ),
              keyboardType: TextInputType.text,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              enableSuggestions: false,
              onFieldSubmitted: (_) => passwordFocusNode.requestFocus(),
              onChanged: (_) {
                if (_loginErrorMessage != null) {
                  _updateUi(() => _loginErrorMessage = null);
                }
              },
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Vui lòng nhập tên đăng nhập hoặc số điện thoại';
                }
                return null;
              },
            ),
            const SizedBox(height: 18),

            // Boxtext: Mật khẩu
            TextFormField(
              controller: _passwordController,
              focusNode: passwordFocusNode,
              textInputAction: TextInputAction.done,
              obscureText: !_isPasswordVisible,
              autocorrect: false,
              enableSuggestions: false,
              onFieldSubmitted: (_) => _handleLogin(formKey),
              onChanged: (_) {
                if (_loginErrorMessage != null) {
                  _updateUi(() => _loginErrorMessage = null);
                }
              },
              style: const TextStyle(
                color: _kTextMain,
                fontSize: 15,
                fontWeight: FontWeight.w400,
              ),
              cursorColor: _kPrimaryBlue,
              decoration: InputDecoration(
                labelText: 'Mật khẩu',
                labelStyle: const TextStyle(
                  color: _kTextSub,
                  fontSize: 14,
                ),
                floatingLabelStyle: const TextStyle(
                  color: _kPrimaryBlue,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
                floatingLabelBehavior: FloatingLabelBehavior.auto,
                prefixIcon: const Icon(
                  Icons.lock_outline,
                  color: _kTextSub,
                  size: 22,
                ),
                filled: true,
                fillColor: Colors.white,
                focusColor: Colors.white,
                hoverColor: Colors.white,
                isDense: true,
                contentPadding: const EdgeInsets.only(
                  left: 12,
                  right: 0,
                  top: 14,
                  bottom: 14,
                ),
                suffixIcon: Container(
                  decoration: const BoxDecoration(
                    border: Border(
                      left: BorderSide(
                        color: inputBorderColor,
                        width: 1.0,
                      ),
                    ),
                  ),
                  child: TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                      ),
                      minimumSize: const Size(60, 48),
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.only(
                          topRight: Radius.circular(10),
                          bottomRight: Radius.circular(10),
                        ),
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () {
                      _updateUi(() {
                        _isPasswordVisible = !_isPasswordVisible;
                      });
                    },
                    child: Text(
                      _isPasswordVisible ? 'Ẩn' : 'Hiện',
                      style: const TextStyle(
                        color: _kPrimaryBlue,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                border: OutlineInputBorder(
                  borderRadius: borderRadius,
                  borderSide: const BorderSide(
                    color: inputBorderColor,
                    width: 1.0,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: borderRadius,
                  borderSide: const BorderSide(
                    color: inputBorderColor,
                    width: 1.0,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: borderRadius,
                  borderSide: const BorderSide(
                    color: _kPrimaryBlue,
                    width: 1.8,
                  ),
                ),
                errorBorder: OutlineInputBorder(
                  borderRadius: borderRadius,
                  borderSide: const BorderSide(
                    color: _kErrColor,
                    width: 1.0,
                  ),
                ),
                focusedErrorBorder: OutlineInputBorder(
                  borderRadius: borderRadius,
                  borderSide: const BorderSide(
                    color: _kErrColor,
                    width: 1.8,
                  ),
                ),
                errorStyle: const TextStyle(
                  color: _kErrColor,
                  fontSize: 12,
                ),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Vui lòng nhập mật khẩu';
                }
                return null;
              },
            ),
            const SizedBox(height: 18),

            if (FeatureFlags.canShowDemoControls) ...[
              // Thanh chạm điền nhanh tài khoản để đăng nhập nhanh
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _kPrimaryBlue.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.touch_app_outlined,
                          size: 14,
                          color: _kPrimaryBlue,
                        ),
                        SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Chạm để điền nhanh tài khoản Demo:',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _kPrimaryBlue,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _buildDemoChip(
                          'HS Cấp 1',
                          'student01',
                          'student123',
                          UserRole.student,
                        ),
                        _buildDemoChip(
                          'HS Cấp 2',
                          'student02',
                          'student123',
                          UserRole.student,
                        ),
                        _buildDemoChip(
                          'HS Cấp 3',
                          'student03',
                          'student123',
                          UserRole.student,
                        ),
                        _buildDemoChip(
                          'Giáo viên',
                          'T001',
                          'teacher123',
                          UserRole.teacher,
                        ),
                        _buildDemoChip(
                          'Admin',
                          'admin',
                          'admin123',
                          UserRole.admin,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Inline Error Banner: phân biệt màu/icon theo loại lỗi (mạng / timeout / máy chủ / xác thực)
            if (_loginErrorMessage != null) ...[
              Builder(
                builder: (_) {
                  final isWarning =
                      _loginErrorCode == 'server_timeout' ||
                      _loginErrorCode == 'server_error';
                  final isOffline = _loginErrorCode == 'network_offline';
                  final bgColor = isWarning
                      ? const Color(0xFFFFFBEB)
                      : const Color(0xFFFEF2F2);
                  final borderColor = isWarning
                      ? const Color(0xFFFCD34D)
                      : const Color(0xFFFCA5A5);
                  final fgColor = isWarning
                      ? const Color(0xFFB45309)
                      : _kErrColor;
                  final icon = isOffline
                      ? Icons.wifi_off_rounded
                      : isWarning
                      ? Icons.cloud_off_rounded
                      : Icons.error_outline_rounded;

                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: bgColor,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(icon, size: 18, color: fgColor),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _loginErrorMessage!,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: fgColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 14),
            ],

            // Nút Đăng nhập
            AppLoadingButton(
              text: 'Đăng nhập',
              loadingText: 'Đang xác thực...',
              isLoading: _isLoading,
              onPressed: () => _handleLogin(formKey),
              backgroundColor: _kPrimaryBlue,
              borderRadius: BorderRadius.circular(10),
              height: 48,
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 8),

            // Nút Quên mật khẩu
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: _showForgotPasswordDialog,
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(50, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Quên mật khẩu?',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: _kPrimaryBlue,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 28),

            // Footer ghi chú nhỏ ở đáy
            const Text(
              'Hệ thống Quản lý Giáo dục - Phiên bản 1.0',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: _kTextSub),
            ),
          ],
        ),
      ),
    );
  }

  // ignore: unused_element
  Widget _buildRoleButton(String text, UserRole role, {bool isLast = false}) {
    final isSelected = _selectedRole == role;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedRole = role;
            _idController.clear();
            _passwordController.clear();
          });
        },
        child: Container(
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? _kPrimaryBlue : Colors.white,
            borderRadius: BorderRadius.zero,
            border: isLast
                ? null
                : const Border(
                    right: BorderSide(color: _kPrimaryBlue, width: 1.2),
                  ),
          ),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isSelected ? Colors.white : _kPrimaryBlue,
            ),
          ),
        ),
      ),
    );
  }

  String _getRoleDisplayName(UserRole role) {
    switch (role) {
      case UserRole.admin:
        return 'Quản trị';
      case UserRole.teacher:
        return 'Giáo viên';
      case UserRole.parent:
        return 'Phụ huynh';
      case UserRole.student:
        return 'Học sinh';
    }
  }

  Widget _buildDemoChip(
    String roleLabel,
    String username,
    String password,
    UserRole role,
  ) {
    final isMatching = _idController.text.trim() == username;
    return InkWell(
      onTap: () {
        _updateUi(() {
          _idController.text = username;
          _passwordController.text = password;
          _selectedRole = role;
          _hasPresetRole = false;
          _loginErrorMessage = null;
        });
      },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: isMatching ? _kPrimaryBlue : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _kPrimaryBlue.withValues(alpha: 0.35)),
        ),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          runSpacing: 2,
          children: [
            Text(
              roleLabel,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isMatching ? Colors.white : _kPrimaryBlue,
              ),
            ),
            Text(
              '($username)',
              style: TextStyle(
                fontSize: 11,
                color: isMatching
                    ? Colors.white.withValues(alpha: 0.9)
                    : _kTextSub,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
