import 'dart:async';

import 'package:ashadeep/core/models/user.dart';
import 'package:ashadeep/core/services/auth_service.dart';
import 'package:ashadeep/utils/constants.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

const Color _kPrimaryBlue = Color(0xFF2457C5);

class ForgotPasswordScreen extends StatefulWidget {
  final String? initialUsername;
  final UserRole? initialRole;
  final AuthService? authService;

  const ForgotPasswordScreen({
    super.key,
    this.initialUsername,
    this.initialRole,
    this.authService,
  });

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _step1FormKey = GlobalKey<FormState>();
  final _step2FormKey = GlobalKey<FormState>();

  late final TextEditingController _usernameController;
  final _otpController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  late final AuthService _authService;

  int _step = 1; // 1: Nhập tài khoản, 2: Nhập OTP & Mật khẩu mới
  bool _isLoading = false;
  bool _obscureNewPassword = true;
  bool _obscureConfirmPassword = true;
  int _resendSeconds = 0;
  Timer? _resendTimer;
  String? _statusMessage;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    _authService = widget.authService ?? AuthService();
    _usernameController = TextEditingController(
      text: widget.initialUsername?.trim() ?? '',
    );
    _newPasswordController.addListener(_refreshPasswordRules);
    _confirmPasswordController.addListener(_refreshPasswordRules);
  }

  void _refreshPasswordRules() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _newPasswordController.removeListener(_refreshPasswordRules);
    _confirmPasswordController.removeListener(_refreshPasswordRules);
    _usernameController.dispose();
    _otpController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _startResendCooldown() {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = 60);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSeconds <= 1) {
        timer.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds--);
      }
    });
  }

  Future<void> _sendOtp() async {
    if (!_step1FormKey.currentState!.validate()) return;
    setState(() {
      _isLoading = true;
      _statusMessage = null;
      _isError = false;
    });

    final result = await _authService.forgotPassword(_usernameController.text);

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result['success'] == true) {
      _startResendCooldown();
      setState(() {
        _step = 2;
        _statusMessage = result['message']?.toString();
        _isError = false;
      });
    } else {
      setState(() {
        _statusMessage =
            result['message']?.toString() ?? 'Không thể gửi mã xác nhận.';
        _isError = true;
      });
    }
  }

  Future<void> _resendOtp() async {
    if (_resendSeconds > 0 || _isLoading) return;
    setState(() {
      _isLoading = true;
      _statusMessage = null;
      _isError = false;
    });

    final result = await _authService.forgotPassword(_usernameController.text);
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result['success'] == true) {
      _startResendCooldown();
      setState(() {
        _statusMessage = result['message']?.toString();
        _isError = false;
      });
    } else {
      setState(() {
        _statusMessage =
            result['message']?.toString() ?? 'Chưa thể gửi lại mã OTP.';
        _isError = true;
      });
    }
  }

  Future<void> _submitResetPassword() async {
    if (!_step2FormKey.currentState!.validate()) return;
    setState(() {
      _isLoading = true;
      _statusMessage = null;
      _isError = false;
    });

    final result = await _authService.resetPassword(
      usernameOrPhone: _usernameController.text,
      otp: _otpController.text,
      newPassword: _newPasswordController.text,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result['message']?.toString() ?? 'Đặt lại mật khẩu thành công!',
          ),
          backgroundColor: AppColors.success,
        ),
      );
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _statusMessage =
            result['message']?.toString() ?? 'Đặt lại mật khẩu thất bại.';
        _isError = true;
      });
    }
  }

  bool get _hasMinLength => _newPasswordController.text.length >= 8;
  bool get _hasLetter => RegExp(r'[a-zA-Z]').hasMatch(_newPasswordController.text);
  bool get _hasDigit => RegExp(r'[0-9]').hasMatch(_newPasswordController.text);
  bool get _passwordsMatch =>
      _newPasswordController.text.isNotEmpty &&
      _newPasswordController.text == _confirmPasswordController.text;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final bgColor = isDark ? const Color(0xFF0F172A) : const Color(0xFFF0F4F9);
    final textMain = isDark ? Colors.white : const Color(0xFF202124);
    final textSub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF5F6368);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: textMain,
        title: const Text(
          'Khôi phục mật khẩu',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.1),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildStepHeader(textMain, textSub),
                    const SizedBox(height: 20),
                    if (_statusMessage != null) ...[
                      _buildStatusBanner(),
                      const SizedBox(height: 16),
                    ],
                    if (_step == 1)
                      _buildStep1Form(textMain, textSub)
                    else
                      _buildStep2Form(textMain, textSub),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepHeader(Color textMain, Color textSub) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _buildStepPill(1, '1. Xác minh', active: _step == 1, done: _step > 1),
            const SizedBox(width: 8),
            _buildStepPill(2, '2. Mật khẩu mới', active: _step == 2, done: false),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          _step == 1 ? 'Quên mật khẩu?' : 'Nhập mã OTP & Mật khẩu mới',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: textMain,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _step == 1
              ? 'Nhập tên đăng nhập, mã học sinh hoặc số điện thoại. Hệ thống sẽ gửi mã OTP 6 chữ số đến số điện thoại đã liên kết.'
              : 'Mã OTP có hiệu lực trong 5 phút. Vui lòng tạo mật khẩu mới đủ mạnh.',
          style: TextStyle(fontSize: 14, color: textSub, height: 1.4),
        ),
      ],
    );
  }

  Widget _buildStepPill(
    int stepNumber,
    String label, {
    required bool active,
    required bool done,
  }) {
    final bg = active || done
        ? _kPrimaryBlue.withValues(alpha: active ? 1.0 : 0.14)
        : Colors.grey.withValues(alpha: 0.14);
    final fg = active
        ? Colors.white
        : (done ? _kPrimaryBlue : Colors.grey.shade600);

    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (done) ...[
              Icon(Icons.check_circle, size: 15, color: fg),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBanner() {
    final color = _isError ? AppColors.error : AppColors.success;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            _isError ? Icons.error_outline : Icons.mark_email_read_outlined,
            size: 18,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _statusMessage!,
              style: TextStyle(
                fontSize: 13.5,
                color: color,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep1Form(Color textMain, Color textSub) {
    return Form(
      key: _step1FormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.initialRole == UserRole.admin) ...[
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Lưu ý: Tài khoản Quản trị viên không hỗ trợ tự đặt lại qua API công khai. Vui lòng liên hệ quản trị hệ thống cấp cao.',
                style: TextStyle(fontSize: 13, height: 1.35),
              ),
            ),
          ],
          TextFormField(
            key: const ValueKey('forgot_username_field'),
            controller: _usernameController,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: 'Tên đăng nhập / Mã HS / SĐT',
              hintText: 'Ví dụ: HS2026001 hoặc 0912345678',
              prefixIcon: const Icon(Icons.person_search_outlined),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Vui lòng nhập tên đăng nhập hoặc số điện thoại.';
              }
              return null;
            },
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 48,
            child: ElevatedButton(
              key: const ValueKey('forgot_send_otp_btn'),
              onPressed: _isLoading ? null : _sendOtp,
              style: ElevatedButton.styleFrom(
                backgroundColor: _kPrimaryBlue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Gửi mã xác nhận',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep2Form(Color textMain, Color textSub) {
    return Form(
      key: _step2FormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            key: const ValueKey('forgot_otp_field'),
            controller: _otpController,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            decoration: InputDecoration(
              labelText: 'Mã OTP (6 chữ số)',
              prefixIcon: const Icon(Icons.pin_outlined),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            validator: (value) {
              if (value == null || !RegExp(r'^\d{6}$').hasMatch(value.trim())) {
                return 'Vui lòng nhập đủ 6 chữ số OTP.';
              }
              return null;
            },
          ),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            runSpacing: 4,
            spacing: 8,
            children: [
              TextButton(
                onPressed: _isLoading
                    ? null
                    : () => setState(() {
                          _step = 1;
                          _statusMessage = null;
                        }),
                child: const Text('Đổi tài khoản'),
              ),
              TextButton(
                onPressed: (_resendSeconds > 0 || _isLoading) ? null : _resendOtp,
                child: Text(
                  _resendSeconds > 0
                      ? 'Gửi lại mã (${_resendSeconds}s)'
                      : 'Gửi lại mã OTP',
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextFormField(
            key: const ValueKey('forgot_new_password_field'),
            controller: _newPasswordController,
            obscureText: _obscureNewPassword,
            decoration: InputDecoration(
              labelText: 'Mật khẩu mới',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureNewPassword ? Icons.visibility_off : Icons.visibility,
                ),
                onPressed: () => setState(
                  () => _obscureNewPassword = !_obscureNewPassword,
                ),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            validator: (value) {
              final pass = value ?? '';
              if (pass.length < 8 ||
                  !RegExp(r'[a-zA-Z]').hasMatch(pass) ||
                  !RegExp(r'[0-9]').hasMatch(pass)) {
                return 'Mật khẩu phải có ít nhất 8 ký tự, gồm chữ cái và chữ số.';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const ValueKey('forgot_confirm_password_field'),
            controller: _confirmPasswordController,
            obscureText: _obscureConfirmPassword,
            decoration: InputDecoration(
              labelText: 'Xác nhận mật khẩu mới',
              prefixIcon: const Icon(Icons.lock_reset_outlined),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureConfirmPassword
                      ? Icons.visibility_off
                      : Icons.visibility,
                ),
                onPressed: () => setState(
                  () => _obscureConfirmPassword = !_obscureConfirmPassword,
                ),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            validator: (value) {
              if (value != _newPasswordController.text) {
                return 'Mật khẩu xác nhận không khớp.';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          _buildRuleItem('Ít nhất 8 ký tự', _hasMinLength, textSub),
          _buildRuleItem('Bao gồm ít nhất 1 chữ cái', _hasLetter, textSub),
          _buildRuleItem('Bao gồm ít nhất 1 chữ số', _hasDigit, textSub),
          _buildRuleItem('Mật khẩu xác nhận trùng khớp', _passwordsMatch, textSub),
          const SizedBox(height: 20),
          SizedBox(
            height: 48,
            child: ElevatedButton(
              key: const ValueKey('forgot_submit_reset_btn'),
              onPressed: _isLoading ? null : _submitResetPassword,
              style: ElevatedButton.styleFrom(
                backgroundColor: _kPrimaryBlue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Đặt lại mật khẩu',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRuleItem(String text, bool passed, Color textSub) {
    final color = passed ? AppColors.success : textSub;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(
            passed ? Icons.check_circle : Icons.radio_button_unchecked,
            size: 15,
            color: color,
          ),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(fontSize: 12.5, color: color),
          ),
        ],
      ),
    );
  }
}
