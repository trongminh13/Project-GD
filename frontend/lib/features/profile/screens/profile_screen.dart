import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/intro/intro_setting_tile.dart';
import 'package:ashadeep/core/services/auth_service.dart';
import 'package:ashadeep/core/theme/theme_manager.dart';
import 'package:ashadeep/utils/constants.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _isLoading = true;
  bool _isEditing = false;
  Map<String, dynamic> _profileData = {};

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _emailController;
  late final TextEditingController _addressController;

  bool get _isDemoMode =>
      ApiConstants.isDemoMode || FeatureFlags.useDemoFallback;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _phoneController = TextEditingController();
    _emailController = TextEditingController();
    _addressController = TextEditingController();
    _fetchProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  void _applyProfileData(Map<String, dynamic> data) {
    _profileData = data;
    _nameController.text =
        data['name']?.toString() ?? data['username']?.toString() ?? '';
    _phoneController.text = data['phone']?.toString() ?? '';
    _emailController.text = data['email']?.toString() ?? '';
    _addressController.text = data['address']?.toString() ?? '';
  }

  Future<void> _fetchProfile() async {
    setState(() => _isLoading = true);

    if (_isDemoMode) {
      final session = AuthService.currentSessionUser;
      final roles = session?['roles'];
      final fallbackRole = (roles is List && roles.isNotEmpty)
          ? roles.first.toString()
          : 'USER';
      final demoData = <String, dynamic>{
        'name': session?['name'] ?? session?['username'] ?? 'Cô Lê Thu Hà',
        'role': session?['role'] ?? fallbackRole,
        'phone': session?['phone'] ?? '0912 345 678',
        'email': session?['email'] ?? 'lethuhagv@truongdaiviet.edu.vn',
        'address': session?['address'] ?? '125 Trần Phú, Hà Đông, Hà Nội',
      };
      if (mounted) {
        setState(() {
          _applyProfileData(demoData);
          _isLoading = false;
        });
      }
      return;
    }

    try {
      final token = await AuthService().getToken();
      if (token == null) {
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      final url = Uri.parse('${ApiConstants.baseUrl}/profile');
      final response = await http.get(
        url,
        headers: {'Authorization': 'Bearer $token'},
      );

      if (!mounted) return;
      if (response.statusCode == 200) {
        final data = Map<String, dynamic>.from(
          json.decode(response.body) as Map,
        );
        setState(() {
          _applyProfileData(data);
          _isLoading = false;
        });
      } else {
        setState(() => _isLoading = false);
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _updateProfile() async {
    if (!_formKey.currentState!.validate()) return;

    if (_isDemoMode) {
      setState(() {
        _profileData = {
          ..._profileData,
          'name': _nameController.text.trim(),
          'phone': _phoneController.text.trim(),
          'address': _addressController.text.trim(),
        };
        if (AuthService.currentSessionUser != null) {
          AuthService.currentSessionUser = {
            ...AuthService.currentSessionUser!,
            'name': _nameController.text.trim(),
            'phone': _phoneController.text.trim(),
            'address': _addressController.text.trim(),
          };
        }
        _isEditing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã cập nhật hồ sơ (chế độ Demo)!'),
          backgroundColor: AppColors.success,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final token = await AuthService().getToken();
      if (token == null) return;

      final url = Uri.parse('${ApiConstants.baseUrl}/profile');
      final body = json.encode({
        'name': _nameController.text.trim(),
        'phone': _phoneController.text.trim(),
        'address': _addressController.text.trim(),
      });

      final response = await http.put(
        url,
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: body,
      );

      if (!mounted) return;
      if (response.statusCode == 200) {
        setState(() => _isEditing = false);
        await _fetchProfile();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Cập nhật hồ sơ thành công!'),
              backgroundColor: AppColors.success,
            ),
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cập nhật hồ sơ thất bại.'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Lỗi kết nối: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  ThemeManager? _tryReadThemeManager() {
    try {
      return Provider.of<ThemeManager>(context, listen: true);
    } catch (_) {
      return null;
    }
  }

  String _roleLabel(dynamic rawRole) {
    final normalized = (rawRole ?? '').toString().toUpperCase();
    if (normalized.contains('TEACHER') || normalized.contains('GIÁO VIÊN')) {
      return 'GIÁO VIÊN';
    }
    if (normalized.contains('ADMIN')) return 'QUẢN TRỊ VIÊN';
    if (normalized.contains('PARENT')) return 'PHỤ HUYNH';
    if (normalized.contains('STUDENT')) return 'HỌC SINH';
    return 'NGƯỜI DÙNG';
  }

  @override
  Widget build(BuildContext context) {
    final themeManager = _tryReadThemeManager();
    final isTeacher = _roleLabel(_profileData['role']) == 'GIÁO VIÊN';

    final scaffold = Scaffold(
      appBar: AppBar(
        title: const Text('Hồ sơ cá nhân'),
        actions: [
          if (!_isLoading)
            IconButton(
              icon: Icon(_isEditing ? Icons.close : Icons.edit),
              tooltip: _isEditing ? 'Hủy chỉnh sửa' : 'Chỉnh sửa hồ sơ',
              onPressed: () {
                setState(() {
                  if (_isEditing) {
                    _applyProfileData(_profileData);
                  }
                  _isEditing = !_isEditing;
                });
              },
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    if (themeManager != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Material(
                          color: Theme.of(context).colorScheme.surface,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(
                              color: AppColors.borderOf(context),
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: SwitchListTile(
                            value: themeManager.isDark,
                            onChanged: (_) => themeManager.toggleTheme(),
                            secondary: Icon(
                              themeManager.isDark
                                  ? Icons.dark_mode
                                  : Icons.light_mode,
                              color: AppColors.primaryOf(context),
                            ),
                            title: Text(
                              'Chế độ Tối (Dark Mode)',
                              style: TextStyle(
                                color: AppColors.textPrimaryOf(context),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              'Chuyển đổi giao diện sáng và tối',
                              style: TextStyle(
                                color: AppColors.textTertiaryOf(context),
                              ),
                            ),
                            activeThumbColor: AppColors.primaryOf(context),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 24),
                      child: Material(
                        color: Theme.of(context).colorScheme.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: AppColors.borderOf(context)),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: IntroSettingTile(
                          title: 'Hiệu ứng mở app',
                          subtitle:
                              'Hiển thị hoạt ảnh Mascot chào mừng khi mở ứng dụng',
                        ),
                      ),
                    ),
                    CircleAvatar(
                      radius: 48,
                      backgroundColor: AppColors.primaryOf(
                        context,
                      ).withValues(alpha: 0.1),
                      child: Icon(
                        Icons.person,
                        size: 56,
                        color: AppColors.primaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _roleLabel(_profileData['role']),
                      style: TextStyle(
                        color: AppColors.primaryOf(context),
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.borderOf(context)),
                      ),
                      child: Column(
                        children: [
                          _buildTextField(
                            label: 'Họ và tên',
                            controller: _nameController,
                            icon: Icons.badge_outlined,
                            enabled: _isEditing,
                          ),
                          const SizedBox(height: 16),
                          _buildTextField(
                            label: 'Số điện thoại',
                            controller: _phoneController,
                            icon: Icons.phone_outlined,
                            enabled: _isEditing,
                            keyboardType: TextInputType.phone,
                          ),
                          const SizedBox(height: 16),
                          _buildTextField(
                            label: 'Email',
                            controller: _emailController,
                            icon: Icons.email_outlined,
                            enabled: false,
                          ),
                          const SizedBox(height: 16),
                          _buildTextField(
                            label: 'Địa chỉ',
                            controller: _addressController,
                            icon: Icons.home_outlined,
                            enabled: isTeacher ? false : _isEditing,
                            maxLines: isTeacher ? 1 : 3,
                            helperText: isTeacher
                                ? 'Địa chỉ công tác do nhà trường quản lý'
                                : null,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (_isEditing)
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          onPressed: _updateProfile,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryOf(context),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            'Lưu thay đổi',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
    );

    if (kIsWeb) {
      return Container(
        color: const Color(0xFF0F172A),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Container(
              decoration: BoxDecoration(
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.28),
                    blurRadius: 28,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: scaffold,
            ),
          ),
        ),
      );
    }
    return scaffold;
  }

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    required IconData icon,
    bool enabled = true,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? helperText,
  }) {
    return TextFormField(
      controller: controller,
      enabled: enabled,
      maxLines: maxLines,
      keyboardType: keyboardType,
      style: TextStyle(
        color: enabled
            ? AppColors.textPrimaryOf(context)
            : AppColors.textTertiaryOf(context),
        fontWeight: enabled ? FontWeight.normal : FontWeight.w500,
      ),
      decoration: InputDecoration(
        labelText: label,
        helperText: helperText,
        prefixIcon: Icon(
          icon,
          color: enabled
              ? AppColors.primaryOf(context)
              : AppColors.textTertiaryOf(context),
        ),
        filled: !enabled,
      ),
      validator: (value) {
        if (!enabled) return null;
        if (value == null || value.trim().isEmpty) {
          return 'Vui lòng nhập $label';
        }
        return null;
      },
    );
  }
}
