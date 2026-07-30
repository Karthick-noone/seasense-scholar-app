import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:seasense_scholar_app/core/theme/app_colors.dart';
import 'package:seasense_scholar_app/features/auth/presentation/providers/auth_provider.dart';
import 'forgot_password_page.dart';
import 'package:flutter/services.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  bool _obscurePassword = true;
  bool _rememberMe = false;

  final TextEditingController userIdController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();

  Future<void> _handleLogin() async {
    if (userIdController.text.isEmpty || passwordController.text.isEmpty) {
      _showMessage("Please enter User ID and Password", isError: true);
      return;
    }

    // Get auth provider
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    // Call login through provider
    final success = await authProvider.login(
      userIdController.text.trim(),
      passwordController.text,
      rememberMe: _rememberMe,
    );

    if (success && mounted) {
      // DON'T navigate manually - let AuthWrapper handle it
      // Just show success and the wrapper will automatically show dashboard
      _showMessage("Login successful!", isError: false);
      // No navigation here!
    } else if (mounted) {
      // Show error message
      _showMessage(
        authProvider.errorMessage ?? "Invalid User ID or Password",
        isError: true,
      );
    }
  }

  void _showMessage(String message, {bool isError = true}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: Duration(seconds: isError ? 3 : 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Set status bar style to dark icons for light background
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness:
            Brightness.dark, // Dark icons for light background
        statusBarBrightness: Brightness.light,
      ),
    );
    final double statusBarHeight = MediaQuery.of(context).padding.top;

    // Listen to auth provider for loading state
    return Consumer<AuthProvider>(
      builder: (context, authProvider, child) {
        return Scaffold(
          backgroundColor: AppColors.primary,
          body: Column(
            children: [
              Container(height: statusBarHeight, color: Colors.white),
              SizedBox(
                height: 280,
                width: double.infinity,
                child: Stack(
                  children: [
                    // Shadow Layer
                    CustomPaint(
                      size: const Size(double.infinity, 250),
                      painter: TopCurveShadowPainter(),
                    ),

                    // Actual Curved Image
                    ClipPath(
                      clipper: TopCurveClipper(),
                      child: Stack(
                        children: [
                          Container(
                            height: 280,
                            width: double.infinity,
                            decoration: const BoxDecoration(
                              image: DecorationImage(
                                image: AssetImage(
                                  "assets/images/login_image.jpg",
                                ),
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          Positioned(
                            top: 20,
                            left: 20,
                            child: Image.asset(
                              "assets/images/seasense-logo.png",
                              height: 35,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Add login_image3 here - outside ClipPath but above everything
                    Image.asset(
                      "assets/images/bg-img2.jpg", // Use .png if it has transparency
                      height: 280,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ],
                ),
              ),
              // Login Section
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 30),
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        const SizedBox(height: 30),

                        const Text(
                          "Welcome Back",
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),

                        const SizedBox(height: 8),

                        const Text(
                          "Login to your account",
                          style: TextStyle(color: Colors.white70),
                        ),

                        const SizedBox(height: 40),

                        _buildTextField(
                          controller: userIdController,
                          label: "User ID",
                          icon: Icons.badge_outlined,
                        ),

                        const SizedBox(height: 20),

                        _buildTextField(
                          controller: passwordController,
                          label: "Password",
                          icon: Icons.lock_outline,
                          obscure: _obscurePassword,
                          suffix: IconButton(
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                              color: Colors.white70,
                            ),
                            onPressed: () {
                              setState(() {
                                _obscurePassword = !_obscurePassword;
                              });
                            },
                          ),
                        ),
                        const SizedBox(height: 15),

                        Row(
                          children: [
                            // Theme(
                            //   data: Theme.of(
                            //     context,
                            //   ).copyWith(unselectedWidgetColor: Colors.white),
                            //   child: Checkbox(
                            //     value: _rememberMe,
                            //     checkColor: const Color(0xFF3F51B5),
                            //     side: const BorderSide(
                            //       color: Colors.white,
                            //       width: 2,
                            //     ),
                            //     activeColor: Colors.white,
                            //     onChanged: (value) {
                            //       setState(() {
                            //         _rememberMe = value!;
                            //       });
                            //     },
                            //   ),
                            // ),

                            // const Text(
                            //   "Remember Me",
                            //   style: TextStyle(color: Colors.white),
                            // ),
                            const Spacer(),

                            TextButton(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const ForgotPasswordPage(),
                                  ),
                                );
                              },
                              child: const Text(
                                "Forgot Password?",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 30),

                        _loginButton(authProvider.isLoading),

                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _loginButton(bool isLoading) {
    return AnimatedScale(
      scale: isLoading ? 0.98 : 1,
      duration: const Duration(milliseconds: 150),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 250),
        opacity: isLoading ? 0.85 : 1,
        child: Container(
          width: double.infinity,
          height: 60,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(40),
            gradient: LinearGradient(
              colors: [
                AppColors.primary, // Color(0xFF2A3B7C)
                AppColors.secondary, // Color(0xFF4A6CB0)
                AppColors.primary.withOpacity(0.8),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(
              color: Colors.white.withOpacity(0.3), // Subtle white border
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withOpacity(0.45),
                blurRadius: 25,
                spreadRadius: 2,
                offset: const Offset(0, 12),
              ),
              BoxShadow(
                color: AppColors.secondary.withOpacity(0.35),
                blurRadius: 35,
                spreadRadius: 4,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(40),
            child: ElevatedButton(
              onPressed: isLoading ? null : _handleLogin,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                disabledBackgroundColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(40),
                ),
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: isLoading
                    ? const SizedBox(
                        key: ValueKey("loader"),
                        height: 24,
                        width: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                        ),
                      )
                    : const Text(
                        "LOGIN",
                        key: ValueKey("text"),
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.5,
                          color: Colors.white,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Keep your existing custom painter classes (unchanged)
class TopCurveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    Path path = Path();
    path.lineTo(0, size.height - 100);
    path.quadraticBezierTo(
      size.width / 2,
      size.height + 30,
      size.width,
      size.height - 100,
    );
    path.lineTo(size.width, 0);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}

class TopCurveShadowPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Path path = Path();
    path.lineTo(0, 250 - 100);
    path.quadraticBezierTo(size.width / 2, 280 + 30, size.width, 280 - 100);
    path.lineTo(size.width, 0);
    path.close();
    canvas.drawShadow(path, Colors.black, 35, false);
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}

Widget _buildTextField({
  required TextEditingController controller,
  required String label,
  required IconData icon,
  bool obscure = false,
  Widget? suffix,
}) {
  return Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(18),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.15),
          blurRadius: 20,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    child: TextField(
      controller: controller,
      obscureText: obscure,
      style: const TextStyle(color: Colors.white, fontSize: 16),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: Colors.white.withOpacity(0.8)),
        floatingLabelStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
        ),
        prefixIcon: Container(
          margin: const EdgeInsets.all(10),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.15),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
        suffixIcon: suffix,
        filled: true,
        fillColor: Colors.white.withOpacity(0.12),
        contentPadding: const EdgeInsets.symmetric(
          vertical: 20,
          horizontal: 20,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(
            color: Colors.white.withOpacity(0.3),
            width: 1,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: Colors.white, width: 1.8),
        ),
      ),
    ),
  );
}
