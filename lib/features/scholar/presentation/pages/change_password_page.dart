import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:seasense_scholar_app/core/theme/app_colors.dart';
import 'package:seasense_scholar_app/providers/change_password_provider.dart';
import 'package:seasense_scholar_app/features/auth/presentation/providers/auth_provider.dart';

class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _formKey = GlobalKey<FormState>();
  
  final currentPasswordController = TextEditingController();
  final newPasswordController = TextEditingController();
  final confirmPasswordController = TextEditingController();
  
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  
  // Password strength
  double _passwordStrength = 0.0;
  String _strengthText = "";
  Color _strengthColor = Colors.grey;
  
  // Validation flags
  bool _hasMinLength = false;
  bool _hasUppercase = false;
  bool _hasLowercase = false;
  bool _hasNumber = false;
  bool _hasSpecialChar = false;
  
  void _checkPasswordStrength(String password) {
    setState(() {
      _hasMinLength = password.length >= 8;
      _hasUppercase = password.contains(RegExp(r'[A-Z]'));
      _hasLowercase = password.contains(RegExp(r'[a-z]'));
      _hasNumber = password.contains(RegExp(r'[0-9]'));
      _hasSpecialChar = password.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>]'));
      
      int strengthCount = 0;
      if (_hasMinLength) strengthCount++;
      if (_hasUppercase) strengthCount++;
      if (_hasLowercase) strengthCount++;
      if (_hasNumber) strengthCount++;
      if (_hasSpecialChar) strengthCount++;
      
      _passwordStrength = strengthCount / 5;
      
      if (_passwordStrength <= 0.4) {
        _strengthText = "Weak";
        _strengthColor = Colors.red;
      } else if (_passwordStrength <= 0.7) {
        _strengthText = "Medium";
        _strengthColor = Colors.orange;
      } else {
        _strengthText = "Strong";
        _strengthColor = Colors.green;
      }
    });
  }
  
  @override
  void initState() {
    super.initState();
    newPasswordController.addListener(() {
      _checkPasswordStrength(newPasswordController.text);
    });
  }
  
Future<void> _changePassword() async {
  if (!_formKey.currentState!.validate()) return;
  
  final changePasswordProvider = Provider.of<ChangePasswordProvider>(
    context,
    listen: false,
  );
  
  final success = await changePasswordProvider.changePassword(
    oldPassword: currentPasswordController.text.trim(),
    newPassword: newPasswordController.text.trim(),
    confirmPassword: confirmPasswordController.text.trim(),
  );
  
  if (mounted) {
    if (success) {
      // Show success message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            "Password changed successfully! Logging out...",
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
      
      // Wait for 2 seconds (snackbar duration)
      await Future.delayed(const Duration(seconds: 2));
      
      // Perform logout
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      await authProvider.logout();
      
      // Navigate to login screen
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          '/',
          (route) => false,
        );
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            changePasswordProvider.error ?? "Failed to change password",
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      );
    }
  }
}
  
  @override
  void dispose() {
    currentPasswordController.dispose();
    newPasswordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }
  
  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final changePasswordProvider = Provider.of<ChangePasswordProvider>(context);
    
    return Scaffold(
      backgroundColor: AppColors.background(context),
      appBar: AppBar(
        title: const Text(
          "Change Password",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
        backgroundColor: AppColors.primary,
        centerTitle: true,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              const SizedBox(height: 20),
              
              // Premium Card Container
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      AppColors.card(context),
                      AppColors.card(context).withOpacity(0.95),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.cardShadow(context).withOpacity(0.2),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                  border: Border.all(
                    color: isDarkMode
                        ? Colors.white.withOpacity(0.05)
                        : Colors.black.withOpacity(0.05),
                    width: 1,
                  ),
                ),
                child: Column(
                  children: [
                    // Animated Lock Icon
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            AppColors.gradientStart,
                            AppColors.gradientEnd,
                          ],
                        ),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.gradientStart.withOpacity(0.3),
                            blurRadius: 15,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.lock_outline,
                        size: 45,
                        color: Colors.white,
                      ),
                    ),
                    
                    const SizedBox(height: 24),
                    
                    // Current Password Field
                    _buildPremiumPasswordField(
                      context,
                      controller: currentPasswordController,
                      label: "Current Password",
                      hint: "Enter your current password",
                      obscure: _obscureCurrent,
                      toggle: () {
                        setState(() {
                          _obscureCurrent = !_obscureCurrent;
                        });
                      },
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return "Current password is required";
                        }
                        return null;
                      },
                    ),
                    
                    const SizedBox(height: 20),
                    
                    // New Password Field
                    _buildPremiumPasswordField(
                      context,
                      controller: newPasswordController,
                      label: "New Password",
                      hint: "Enter new password",
                      obscure: _obscureNew,
                      toggle: () {
                        setState(() {
                          _obscureNew = !_obscureNew;
                        });
                      },
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return "New password is required";
                        }
                        if (value.length < 8) {
                          return "Password must be at least 8 characters";
                        }
                        if (!value.contains(RegExp(r'[A-Z]'))) {
                          return "Must contain at least one uppercase letter";
                        }
                        if (!value.contains(RegExp(r'[a-z]'))) {
                          return "Must contain at least one lowercase letter";
                        }
                        if (!value.contains(RegExp(r'[0-9]'))) {
                          return "Must contain at least one number";
                        }
                        if (!value.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>]'))) {
                          return "Must contain at least one special character";
                        }
                        return null;
                      },
                    ),
                    
                    // Password Strength Indicator
                    if (newPasswordController.text.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: LinearProgressIndicator(
                                    value: _passwordStrength,
                                    backgroundColor: isDarkMode
                                        ? Colors.grey.shade800
                                        : Colors.grey.shade200,
                                    color: _strengthColor,
                                    minHeight: 6,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                _strengthText,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _strengthColor,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          // Password Requirements
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: isDarkMode
                                  ? Colors.grey.shade800.withOpacity(0.5)
                                  : Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              children: [
                                _buildRequirementTile(
                                  "Minimum 8 characters",
                                  _hasMinLength,
                                ),
                                const SizedBox(height: 6),
                                _buildRequirementTile(
                                  "At least one uppercase letter (A-Z)",
                                  _hasUppercase,
                                ),
                                const SizedBox(height: 6),
                                _buildRequirementTile(
                                  "At least one lowercase letter (a-z)",
                                  _hasLowercase,
                                ),
                                const SizedBox(height: 6),
                                _buildRequirementTile(
                                  "At least one number (0-9)",
                                  _hasNumber,
                                ),
                                const SizedBox(height: 6),
                                _buildRequirementTile(
                                  "At least one special character (!@#\$%^&*)",
                                  _hasSpecialChar,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                    
                    const SizedBox(height: 20),
                    
                    // Confirm Password Field
                    _buildPremiumPasswordField(
                      context,
                      controller: confirmPasswordController,
                      label: "Confirm Password",
                      hint: "Confirm your new password",
                      obscure: _obscureConfirm,
                      toggle: () {
                        setState(() {
                          _obscureConfirm = !_obscureConfirm;
                        });
                      },
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return "Please confirm your password";
                        }
                        if (value != newPasswordController.text) {
                          return "Passwords do not match";
                        }
                        return null;
                      },
                    ),
                    
                    const SizedBox(height: 30),
                    
                    // Change Password Button
                    SizedBox(
                      width: double.infinity,
                      height: 55,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          elevation: 3,
                          shadowColor: AppColors.primary.withOpacity(0.5),
                        ),
                        onPressed: changePasswordProvider.isLoading
                            ? null
                            : _changePassword,
                        child: changePasswordProvider.isLoading
                            ? const SizedBox(
                                height: 24,
                                width: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                "Update Password",
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),
                    
                    const SizedBox(height: 16),
                    
                    // Security Tip
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            AppColors.gradientStart.withOpacity(0.1),
                            AppColors.gradientEnd.withOpacity(0.1),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.shield_outlined,
                            size: 18,
                            color: AppColors.iconColors(context),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              "Use a strong password that you don't use for other accounts",
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary(context),
                                height: 1.3,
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
    );
  }
  
  Widget _buildRequirementTile(String text, bool isValid) {
    return Row(
      children: [
        Icon(
          isValid ? Icons.check_circle : Icons.circle_outlined,
          size: 14,
          color: isValid ? Colors.green : Colors.grey,
        ),
        const SizedBox(width: 8),
        Text(
          text,
          style: TextStyle(
            fontSize: 11,
            color: isValid ? Colors.green : Colors.grey,
            // decoration: isValid ? TextDecoration.lineThrough : null,
          ),
        ),
      ],
    );
  }
  
  Widget _buildPremiumPasswordField(
    BuildContext context, {
    required TextEditingController controller,
    required String label,
    required String hint,
    required bool obscure,
    required VoidCallback toggle,
    required String? Function(String?) validator,
  }) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    
    return TextFormField(
      controller: controller,
      obscureText: obscure,
      style: TextStyle(
        fontSize: 15,
        color: isDarkMode ? Colors.white : Colors.black87,
      ),
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: TextStyle(
          color: isDarkMode ? Colors.white70 : Colors.grey.shade600,
          fontWeight: FontWeight.w500,
        ),
        hintStyle: TextStyle(
          color: isDarkMode ? Colors.white38 : Colors.grey.shade400,
        ),
        prefixIcon: Icon(
          Icons.lock_outline,
          color: AppColors.iconColors(context),
          size: 20,
        ),
        suffixIcon: IconButton(
          icon: Icon(
            obscure ? Icons.visibility_off : Icons.visibility,
            size: 18,
            color: isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600,
          ),
          onPressed: toggle,
        ),
        filled: true,
        fillColor: isDarkMode 
            ? Colors.grey.shade800.withOpacity(0.5)
            : Colors.grey.shade50,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: AppColors.primary,
            width: 1.5,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Colors.red, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Colors.red, width: 1.5),
        ),
        errorStyle: const TextStyle(
          color: Colors.red,
          fontSize: 11,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
      ),
    );
  }
}