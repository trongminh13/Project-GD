import 'dart:ui';
import "package:ashadeep/features/student/screens/student_dashboard_screen.dart";
import "package:ashadeep/features/auth/screens/force_change_password_screen.dart";
import "package:ashadeep/features/auth/screens/forgot_password_screen.dart";
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ashadeep/core/services/auth_service.dart';
import 'package:ashadeep/core/models/user.dart';
import 'package:ashadeep/core/widgets/app_loading_button.dart';
import 'package:ashadeep/features/admin/screens/dashboard_screen.dart';
import 'package:ashadeep/features/teacher/screens/teacher_dashboard_screen.dart';
import 'package:ashadeep/features/parent/screens/parent_dashboard_screen.dart';
import 'package:ashadeep/utils/constants.dart';
import 'package:ashadeep/core/config/feature_flags.dart';

// Bộ màu chuẩn định nghĩa từ bản mẫu HTML demo
const Color _kPrimaryBlue = Color(0xFF2457C5); // Mã màu xanh chuẩn HTML demo
const Color _kTextMain = Color(0xFF202124); // Màu chữ chính đen đậm #202124
const Color _kTextSub = Color(0xFF5F6368); // Màu chữ phụ #5F6368
const Color _kBorderColor = Color(0xFF5F6368); // Viền ô nhập #5F6368
const Color _kErrColor = Color(0xFFC62828); // Màu đỏ báo lỗi #C62828

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _idController = TextEditingController();
  final _passwordController = TextEditingController();

  final _authService = AuthService();
  bool _isLoading = false;
  bool _isPasswordVisible = false;
  UserRole _selectedRole =
      UserRole.student; // Default: Học sinh (vai trò đầu tiên từ trái sang)

  @override
  void dispose() {
    _idController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _handleLogin() async {
    if (_formKey.currentState!.validate()) {
      _loginWithPassword();
    }
  }

  void _loginWithPassword() async {
    setState(() => _isLoading = true);
    final result = await _authService.login(
      _idController.text.trim(),
      _passwordController.text.trim(),
    );
    setState(() => _isLoading = false);

    _handleLoginResult(result);
  }

  void _handleLoginResult(Map<String, dynamic> result) {
    if (result['success'] == true) {
      final user = result['user'] as User;
      if (!mounted) return;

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

      if (user.role == UserRole.student) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => const StudentDashboardScreen(),
          ),
        );
        return;
      } else if (user.role == UserRole.admin) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (context) => const DashboardScreen()),
        );
        return;
      } else if (user.role == UserRole.teacher) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => TeacherDashboardScreen(
              teacherId: user.id,
              teacherName: user.name,
            ),
          ),
        );
        return;
      } else if (user.role == UserRole.parent) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => const ParentDashboardScreen(),
          ),
        );
        return;
      }
    } else {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result['message'] ?? 'Đăng nhập không thành công'),
          backgroundColor: _kErrColor,
          duration: const Duration(seconds: 4),
        ),
      );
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

  DateTime? _lastPressedAt;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) async {
        if (didPop) return;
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
        body: Stack(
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
              child: Container(color: Colors.white.withValues(alpha: 0.08)),
            ),
            // Form đăng nhập trên nền Kính Mờ (Glassmorphism) trong suốt sang trọng
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20.0,
                      vertical: 24.0,
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 28.0,
                        vertical: 32.0,
                      ),
                      decoration: BoxDecoration(
                        color: Colors
                            .white, // Màu trắng 100% rõ nét, không trong suốt
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.18),
                            blurRadius: 30,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Header căn lề trái theo phong cách hiện đại và mẫu HTML demo
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  color: _kPrimaryBlue.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: const Icon(
                                  Icons.school_rounded,
                                  size: 30,
                                  color: _kPrimaryBlue,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'HỆ THỐNG GIÁO DỤC',
                              textAlign: TextAlign.left,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 1.1,
                                color: _kTextSub,
                              ),
                            ),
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

                            // Boxtext: Tên đăng nhập hoặc số điện thoại (với hiệu ứng Floating Label animation khi ấn vào)
                            TextFormField(
                              key: ValueKey('id_field_${_selectedRole.name}'),
                              controller: _idController,
                              style: const TextStyle(
                                color: _kTextMain,
                                fontSize: 15,
                                fontWeight: FontWeight.w400,
                              ),
                              cursorColor: _kPrimaryBlue,
                              decoration: const InputDecoration(
                                labelText: 'Tên đăng nhập hoặc số điện thoại',
                                labelStyle: TextStyle(
                                  color: _kTextSub,
                                  fontSize: 14,
                                ),
                                floatingLabelStyle: TextStyle(
                                  color: _kPrimaryBlue,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                                floatingLabelBehavior:
                                    FloatingLabelBehavior.auto,
                                prefixIcon: Icon(
                                  Icons.person_outline,
                                  color: _kTextSub,
                                  size: 22,
                                ),
                                filled: true,
                                fillColor: Colors.white,
                                focusColor: Colors.white,
                                hoverColor: Colors.white,
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 14,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.zero,
                                  borderSide: BorderSide(
                                    color: _kBorderColor,
                                    width: 1.0,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.zero,
                                  borderSide: BorderSide(
                                    color: _kBorderColor,
                                    width: 1.0,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.zero,
                                  borderSide: BorderSide(
                                    color: _kPrimaryBlue,
                                    width: 2.0,
                                  ),
                                ),
                                errorBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.zero,
                                  borderSide: BorderSide(
                                    color: _kErrColor,
                                    width: 1.0,
                                  ),
                                ),
                                focusedErrorBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.zero,
                                  borderSide: BorderSide(
                                    color: _kErrColor,
                                    width: 2.0,
                                  ),
                                ),
                                errorStyle: TextStyle(
                                  color: _kErrColor,
                                  fontSize: 12,
                                ),
                              ),
                              keyboardType: TextInputType.text,
                              autocorrect: false,
                              enableSuggestions: false,
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'Vui lòng nhập tên đăng nhập hoặc số điện thoại';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 18),

                            // Boxtext: Mật khẩu (với hiệu ứng Floating Label animation khi ấn vào)
                            TextFormField(
                              controller: _passwordController,
                              obscureText: !_isPasswordVisible,
                              autocorrect: false,
                              enableSuggestions: false,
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
                                floatingLabelBehavior:
                                    FloatingLabelBehavior.auto,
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
                                        color: _kBorderColor,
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
                                        borderRadius: BorderRadius.zero,
                                      ),
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    onPressed: () {
                                      setState(() {
                                        _isPasswordVisible =
                                            !_isPasswordVisible;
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
                                border: const OutlineInputBorder(
                                  borderRadius: BorderRadius.zero,
                                  borderSide: BorderSide(
                                    color: _kBorderColor,
                                    width: 1.0,
                                  ),
                                ),
                                enabledBorder: const OutlineInputBorder(
                                  borderRadius: BorderRadius.zero,
                                  borderSide: BorderSide(
                                    color: _kBorderColor,
                                    width: 1.0,
                                  ),
                                ),
                                focusedBorder: const OutlineInputBorder(
                                  borderRadius: BorderRadius.zero,
                                  borderSide: BorderSide(
                                    color: _kPrimaryBlue,
                                    width: 2.0,
                                  ),
                                ),
                                errorBorder: const OutlineInputBorder(
                                  borderRadius: BorderRadius.zero,
                                  borderSide: BorderSide(
                                    color: _kErrColor,
                                    width: 1.0,
                                  ),
                                ),
                                focusedErrorBorder: const OutlineInputBorder(
                                  borderRadius: BorderRadius.zero,
                                  borderSide: BorderSide(
                                    color: _kErrColor,
                                    width: 2.0,
                                  ),
                                ),
                                errorStyle: const TextStyle(
                                  color: _kErrColor,
                                  fontSize: 12,
                                ),
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Vui lòng nhập mật khẩu';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 18),

                            // Tạm thời comment ẩn tiêu đề chọn vai trò và thanh vai trò theo yêu cầu
                            /*
                    // Label: Vai trò
                    const Text(
                      'Vui lòng chọn vai trò và đăng nhập vào hệ thống',
                      textAlign: TextAlign.left,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: _kTextMain,
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Thanh chọn vai trò: 4 vai trò Việt hóa với viền xanh #2457C5, cao đúng 44px
                    Container(
                      height: 44,
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: _kPrimaryBlue,
                          width: 1.2,
                        ),
                        borderRadius: BorderRadius.zero,
                      ),
                      child: Row(
                        children: [
                          _buildRoleButton('Học sinh', UserRole.student, isLast: false),
                          _buildRoleButton('Phụ huynh', UserRole.parent, isLast: false),
                          _buildRoleButton('Giáo viên', UserRole.teacher, isLast: false),
                          _buildRoleButton('Quản trị', UserRole.admin, isLast: true),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    */

                            // Thanh chạm điền nhanh tài khoản Demo khi ở môi trường Demo/Web
                            if (ApiConstants.isDemoMode ||
                                FeatureFlags.useDemoFallback) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors
                                      .white, // Khung màu trắng 100% rõ ràng
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: _kPrimaryBlue.withValues(
                                      alpha: 0.25,
                                    ),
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
                                        // _buildDemoChip('Admin', 'admin', 'admin123', UserRole.admin),
                                        // _buildDemoChip('Phụ huynh', '9910157611', '123456', UserRole.parent),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                            ] else ...[
                              const SizedBox(height: 4),
                            ],

                            // Nút Đăng nhập: cao đúng 48px, nền xanh #2457C5, chữ trắng font 16 w600
                            AppLoadingButton(
                              text: 'Đăng nhập',
                              loadingText: 'Đang xác thực...',
                              isLoading: _isLoading,
                              onPressed: _handleLogin,
                              backgroundColor: _kPrimaryBlue,
                              borderRadius: BorderRadius.circular(8),
                              height: 48,
                              textStyle: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 8),

                            // Nút Quên mật khẩu: chữ xanh #2457C5, font 15 w600, căn lề trái như HTML demo
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton(
                                onPressed: _showForgotPasswordDialog,
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  minimumSize: const Size(50, 36),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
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
                            const SizedBox(height: 32),

                            // Footer ghi chú nhỏ ở đáy
                            const Text(
                              'Hệ thống Quản lý Giáo dục - Phiên bản 1.0',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12, color: _kTextSub),
                            ),
                          ],
                        ),
                      ),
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
        setState(() {
          _idController.text = username;
          _passwordController.text = password;
          _selectedRole = role;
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
