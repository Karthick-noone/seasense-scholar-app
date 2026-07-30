// lib/features/scholar/presentation/pages/profile_page.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'full_image_view.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../providers/scholar_provider.dart';
import '../../../../providers/theme_provider.dart';
import 'package:seasense_scholar_app/providers/work_progress_provider.dart';
import 'package:flutter/services.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage>
    with TickerProviderStateMixin {
  File? _image;
  final picker = ImagePicker();
  bool _isUploading = false; // Separate loading state for image operations

  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  final ScrollController _scrollController = ScrollController();
  bool _isScrolled = false;

  @override
  void initState() {
    super.initState();
    _loadImage();
    _loadScholarData();

    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _fadeController, curve: Curves.easeIn));
    _fadeController.forward();

    _scrollController.addListener(_onScroll);
  }

  Future<void> _onRefresh() async {
    print("🔄 Refreshing profile data...");

    try {
      final scholarProvider = Provider.of<ScholarProvider>(
        context,
        listen: false,
      );

      await _clearAllImageCaches();
      await scholarProvider.fetchScholar();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile refreshed successfully'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      print("❌ Refresh error: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to refresh: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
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

  Future<void> _uploadImage(ScholarProvider scholarProvider) async {
    final picked = await picker.pickImage(source: ImageSource.gallery);

    if (picked != null) {
      final imageFile = File(picked.path);

      // Show loading indicator only for the image area
      setState(() {
        _isUploading = true;
        _image = imageFile; // Show local image immediately for better UX
      });

      // Upload to server
      final success = await scholarProvider.uploadProfileImage(imageFile);

      if (mounted) {
        setState(() {
          _isUploading = false;
        });

        if (success) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.remove("profile_image");

          // Clear local image to show network image
          setState(() {
            _image = null;
          });

          _showMessage('Profile image uploaded successfully!', isError: false);
        } else {
          // Reload the original image
          await _loadImage();
          setState(() {});

          _showMessage(
            scholarProvider.error ?? 'Failed to upload image',
            isError: true,
          );
        }
      }
    }
  }

  Future<void> _deleteImage(ScholarProvider scholarProvider) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text("Delete Profile Image"),
          content: const Text(
            "Are you sure you want to delete your profile image?",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text("Cancel"),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text("Delete", style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );

    if (confirm == true) {
      setState(() {
        _isUploading = true;
      });

      final success = await scholarProvider.deleteProfileImage();

      if (mounted) {
        setState(() {
          _isUploading = false;
        });

        if (success) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.remove("profile_image");

          setState(() {
            _image = null;
          });

          _showMessage('Profile image deleted successfully!', isError: false);
        } else {
          _showMessage(
            scholarProvider.error ?? 'Failed to delete image',
            isError: true,
          );
        }
      }
    }
  }

  Widget _buildProfileImageWithMenu(ScholarProvider scholarProvider) {
    return Stack(
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withOpacity(0.3),
                blurRadius: 15,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Container(
            width: 110,
            height: 130,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.gradientStart, AppColors.gradientEnd],
              ),
              borderRadius: BorderRadius.circular(15),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: GestureDetector(
                onTap: () {
                  if (_image != null ||
                      scholarProvider.scholarProfileImage.isNotEmpty) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => FullImageView(
                          imageFile: _image,
                          imageUrl: scholarProvider.scholarProfileImage,
                        ),
                      ),
                    );
                  }
                },
                child: Container(
                  width: 110,
                  height: 130,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: _buildProfileImageSquare(scholarProvider),
                ),
              ),
            ),
          ),
        ),
        // Camera Button with localized loading state
        Positioned(
          bottom: 0,
          right: 0,
          child: _isUploading
              ? Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.gradientStart, AppColors.gradientEnd],
                    ),
                    shape: BoxShape.circle,
                  ),
                  child: const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  ),
                )
              : PopupMenuButton<String>(
                  onSelected: (value) async {
                    if (value == 'upload') {
                      await _uploadImage(scholarProvider);
                    } else if (value == 'delete') {
                      await _deleteImage(scholarProvider);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          AppColors.gradientStart,
                          AppColors.gradientEnd,
                        ],
                      ),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.iconColors(context).withOpacity(0.3),
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.camera_alt,
                      size: 16,
                      color: AppColors.white,
                    ),
                  ),
                  itemBuilder: (BuildContext context) {
                    final List<PopupMenuEntry<String>> items = [
                      const PopupMenuItem<String>(
                        value: 'upload',
                        child: Row(
                          children: [
                            Icon(Icons.upload, size: 20),
                            SizedBox(width: 12),
                            Text('Upload New Image'),
                          ],
                        ),
                      ),
                    ];

                    final hasImage =
                        _image != null ||
                        scholarProvider.scholarProfileImage.isNotEmpty;

                    if (hasImage) {
                      items.add(
                        const PopupMenuItem<String>(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(Icons.delete, size: 20, color: Colors.red),
                              SizedBox(width: 12),
                              Text(
                                'Delete Image',
                                style: TextStyle(color: Colors.red),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    return items;
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _clearAllImageCaches() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove("profile_image");

      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
      print("✅ All caches cleared");
    } catch (e) {
      print("❌ Error clearing caches: $e");
    }
  }

  void _loadScholarData() async {
    final scholarProvider = Provider.of<ScholarProvider>(
      context,
      listen: false,
    );
    if (scholarProvider.scholar == null) {
      await scholarProvider.fetchScholar();
    }
    final workProgressProvider = Provider.of<WorkProgressProvider>(
      context,
      listen: false,
    );
    await workProgressProvider.fetchWorkProgress();
  }

  void _onScroll() {
    if (_scrollController.offset > 50 && !_isScrolled) {
      setState(() {
        _isScrolled = true;
      });
    } else if (_scrollController.offset <= 50 && _isScrolled) {
      setState(() {
        _isScrolled = false;
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  Future<void> _loadImage() async {
    final prefs = await SharedPreferences.getInstance();
    final path = prefs.getString("profile_image");

    if (path != null) {
      setState(() {
        _image = File(path);
      });
    }
  }

  String _formatDate(String dateStr) {
    try {
      final dateTime = DateTime.parse(dateStr);
      final day = dateTime.day.toString().padLeft(2, '0');
      final month = _getMonthName(dateTime.month);
      final year = dateTime.year;
      return "$day $month $year";
    } catch (e) {
      return dateStr;
    }
  }

  String _getMonthName(int month) {
    const months = [
      "Jan",
      "Feb",
      "Mar",
      "Apr",
      "May",
      "Jun",
      "Jul",
      "Aug",
      "Sep",
      "Oct",
      "Nov",
      "Dec",
    ];
    return months[month - 1];
  }

  Widget _buildProfileImageSquare(ScholarProvider scholarProvider) {
    final imageUrl = scholarProvider.scholarProfileImage;

    if (_image != null) {
      return Image.file(
        _image!,
        width: 100,
        height: 150,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return Icon(
            Icons.person,
            size: 50,
            color: AppColors.iconColors(context),
          );
        },
      );
    }

    if (imageUrl.isNotEmpty) {
      return CachedNetworkImage(
        imageUrl: imageUrl,
        width: 100,
        height: 150,
        fit: BoxFit.cover,
        placeholder: (context, url) => Center(
          child: CircularProgressIndicator(color: AppColors.gradientStart),
        ),
        errorWidget: (context, url, error) =>
            Icon(Icons.person, size: 50, color: AppColors.iconColors(context)),
      );
    }

    return Icon(Icons.person, size: 50, color: AppColors.iconColors(context));
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: AppColors.background(context),
      body: Consumer<ScholarProvider>(
        builder: (context, scholarProvider, child) {
          if (scholarProvider.isLoading && scholarProvider.scholar == null) {
            return const Center(child: CircularProgressIndicator());
          }

          if (scholarProvider.error != null &&
              scholarProvider.scholar == null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.error_outline,
                    size: 64,
                    color: Colors.red.shade300,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Error loading profile',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: AppColors.title(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    scholarProvider.error!,
                    style: TextStyle(color: AppColors.textSecondary(context)),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () => scholarProvider.fetchScholar(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.gradientStart,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }

          final scholar = scholarProvider.scholar;
          if (scholar == null) {
            return const Center(child: Text('No data available'));
          }

          return FadeTransition(
            opacity: _fadeAnimation,
            child: RefreshIndicator(
              onRefresh: _onRefresh,
              color: AppColors.gradientStart,
              backgroundColor: Colors.white,
              child: Stack(
                children: [
                  Container(
                    height: 200,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          AppColors.gradientStart,
                          AppColors.gradientEnd,
                        ],
                      ),
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(40),
                        bottomRight: Radius.circular(40),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          right: -30,
                          top: -10,
                          child: Container(
                            width: 130,
                            height: 130,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.white.withOpacity(0.1),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 35, 16, 0),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              IconButton(
                                icon: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppColors.white.withOpacity(0.2),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.arrow_back_ios_new,
                                    size: 18,
                                    color: AppColors.white,
                                  ),
                                ),
                                onPressed: () => Navigator.pop(context),
                              ),
                              Consumer<ThemeProvider>(
                                builder: (context, themeProvider, child) {
                                  return IconButton(
                                    icon: Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withOpacity(0.2),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        themeProvider.isDarkMode
                                            ? Icons.light_mode
                                            : Icons.dark_mode,
                                        size: 18,
                                        color: Colors.white,
                                      ),
                                    ),
                                    onPressed: () =>
                                        themeProvider.toggleTheme(),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    children: [
                      const SizedBox(height: 90),
                      Container(
                        color: AppColors.transparent,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 10,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildProfileImageWithMenu(scholarProvider),
                              const SizedBox(width: 20),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Text(
                                      scholarProvider.name,
                                      style: TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            AppColors.gradientStart,
                                            AppColors.gradientEnd,
                                          ],
                                        ),
                                        borderRadius: BorderRadius.circular(15),
                                      ),
                                      child: Text(
                                        scholarProvider.scholarId,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                    if (scholarProvider
                                        .formattedRegDate
                                        .isNotEmpty)
                                      const SizedBox(height: 8),
                                    if (scholarProvider
                                        .formattedRegDate
                                        .isNotEmpty)
                                      Center(
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.calendar_today_outlined,
                                              size: 12,
                                              color: Colors.white,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              "D.O.Reg: ${scholarProvider.formattedRegDate}",
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: Colors.white,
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
                      const SizedBox(height: 5),
                      Expanded(
                        child: NotificationListener<ScrollNotification>(
                          onNotification: (scrollNotification) {
                            if (scrollNotification
                                is ScrollUpdateNotification) {
                              _onScroll();
                            }
                            return true;
                          },
                          child: ListView(
                            controller: _scrollController,
                            padding: EdgeInsets.zero,
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _buildPersonalInfoCard(
                                      context,
                                      mobile: scholarProvider.mobile,
                                      email: scholarProvider.email,
                                      regDate: scholarProvider.formattedRegDate,
                                    ),

                                    // Secondary Emails Card
                                    if (scholarProvider.hasSecondaryEmails)
                                      _buildSecondaryEmailsCard(
                                        context,
                                        scholarProvider.secondaryEmails,
                                      ),

                                    // Secondary Emails Card
                                    if (scholarProvider.hasSecondaryContacts)
                                      _buildSecondaryContactsCard(
                                        context,
                                        scholarProvider.secondaryContacts,
                                      ),
                                    const SizedBox(height: 5),
                                    _sectionTitle(
                                      context,
                                      "Work Information",
                                      Icons.work_outline,
                                    ),
                                    const SizedBox(height: 16),
                                    _infoCard(
                                      context,
                                      icon: Icons.domain,
                                      label: "Domain",
                                      value: scholarProvider.domainName,
                                    ),
                                    _infoCard(
                                      context,
                                      icon: Icons.book,
                                      label: "Journal Index",
                                      value: scholarProvider.journalIndex,
                                    ),
                                    _infoCard(
                                      context,
                                      icon: Icons.person_outline,
                                      label: "Technical Expert",
                                      value: scholarProvider.techExpert,
                                    ),
                                    _infoCard(
                                      context,
                                      icon: Icons.phone,
                                      label: "Technical Expert Contact",
                                      value: scholarProvider.techExpertContact,
                                    ),
                                    _infoCard(
                                      context,
                                      icon: Icons.person,
                                      label: "BDA Name",
                                      value: scholarProvider.bdaName,
                                    ),
                                    _infoCard(
                                      context,
                                      icon: Icons.phone,
                                      label: "BDA Contact",
                                      value: scholarProvider.bdaContact,
                                    ),
                                    const SizedBox(height: 5),
                                    _buildWorkProgressCard(context),
                                    const SizedBox(height: 16),
                                    _infoCard(
                                      context,
                                      icon: Icons.description_outlined,
                                      label: "Work Description",
                                      value: scholarProvider.workDesc,
                                      isMultiline: true,
                                    ),
                                    const SizedBox(height: 30),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildWorkProgressCard(BuildContext context) {
    final workProgressProvider = Provider.of<WorkProgressProvider>(context);

    // Check if there's actual data
    final hasValidData =
        workProgressProvider.workProgress != null &&
        (workProgressProvider.progressPercentage > 0 ||
            workProgressProvider.latestNote.isNotEmpty);

    // Don't show anything if no valid data
    if (!hasValidData) {
      return const SizedBox.shrink();
    }

    final progress = workProgressProvider.progressPercentage / 100;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.gradientStart, AppColors.gradientEnd],
        ),
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: AppColors.iconColors(context).withOpacity(0.3),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "Work Progress",
                style: TextStyle(
                  color: AppColors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  "${workProgressProvider.progressPercentage}%",
                  style: const TextStyle(
                    color: AppColors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: progress),
            duration: const Duration(milliseconds: 1500),
            curve: Curves.easeOutCubic,
            builder: (context, value, child) {
              return Stack(
                children: [
                  Container(
                    height: 10,
                    decoration: BoxDecoration(
                      color: AppColors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  FractionallySizedBox(
                    widthFactor: value,
                    child: Container(
                      height: 10,
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.white.withOpacity(0.5),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Expanded(
              //   child: Text(
              //     workProgressProvider.latestNote != null &&
              //             workProgressProvider.latestNote
              //                 .toString()
              //                 .trim()
              //                 .isNotEmpty
              //         ? "Notes: ${workProgressProvider.latestNote}"
              //         : "",
              //     style: TextStyle(
              //       color: AppColors.white70(context),
              //       fontSize: 13,
              //     ),
              //     overflow: TextOverflow.ellipsis,
              //   ),
              // ),
              const SizedBox(width: 8),
              Text(
                _formatDate(workProgressProvider.lastUpdateDate),
                style: const TextStyle(
                  color: AppColors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title, IconData icon) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.iconColors(context).withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 18, color: AppColors.iconColors(context)),
        ),
        const SizedBox(width: 12),
        Text(
          title,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppColors.title(context),
            letterSpacing: 0.3,
          ),
        ),
      ],
    );
  }

  Widget _buildSecondaryEmailsCard(
    BuildContext context,
    List<String> secondaryEmails,
  ) {
    if (secondaryEmails.isEmpty) return const SizedBox.shrink();

    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: AppColors.cardShadow(context),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.iconColors(context).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.alternate_email,
                  size: 18,
                  color: AppColors.iconColors(context),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                "Secondary Email Addresses",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.title(context),
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Email List - Each email in its own row
          ...secondaryEmails.asMap().entries.map((entry) {
            final index = entry.key;
            final email = entry.value;
            final isLast = index == secondaryEmails.length - 1;

            return Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Bullet point or numbered indicator
                    Container(
                      margin: const EdgeInsets.only(top: 0, right: 12),
                      child: CircleAvatar(
                        radius: 10,
                        backgroundColor: AppColors.gradientStart.withOpacity(
                          0.2,
                        ),
                        child: Text(
                          "${index + 1}",
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: AppColors.gradientStart,
                          ),
                        ),
                      ),
                    ),
                    // Email with copy icon
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              email,
                              style: TextStyle(
                                fontSize: 14,
                                color: AppColors.title(context),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          // IconButton(
                          //   icon: Icon(
                          //     Icons.copy,
                          //     size: 18,
                          //     color: AppColors.iconColors(context),
                          //   ),
                          //   onPressed: () {
                          //     // Copy email to clipboard
                          //     _copyToClipboard(email);
                          //   },
                          //   tooltip: 'Copy email',
                          // ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (!isLast)
                  Padding(
                    padding: const EdgeInsets.only(left: 30, top: 8, bottom: 8),
                    child: Divider(
                      height: 1,
                      color: isDarkMode
                          ? Colors.grey.shade700
                          : Colors.grey.shade300,
                    ),
                  ),
              ],
            );
          }).toList(),

          // Info note
          // const SizedBox(height: 12),
          // Container(
          //   padding: const EdgeInsets.all(12),
          //   decoration: BoxDecoration(
          //     color: AppColors.iconColors(context).withOpacity(0.05),
          //     borderRadius: BorderRadius.circular(12),
          //     border: Border.all(
          //       color: AppColors.iconColors(context).withOpacity(0.1),
          //     ),
          //   ),
          //   child: Row(
          //     children: [
          //       Icon(
          //         Icons.info_outline,
          //         size: 16,
          //         color: AppColors.iconColors(context),
          //       ),
          //       const SizedBox(width: 8),
          //       Expanded(
          //         child: Text(
          //           "These are your registered secondary email addresses",
          //           style: TextStyle(
          //             fontSize: 12,
          //             color: AppColors.textSecondary(context),
          //           ),
          //         ),
          //       ),
          //     ],
          //   ),
          // ),
        ],
      ),
    );
  }
  Widget _buildSecondaryContactsCard(
    BuildContext context,
    List<String> secondaryContacts,
  ) {
    if (secondaryContacts.isEmpty) return const SizedBox.shrink();

    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: AppColors.cardShadow(context),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.iconColors(context).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.mobile_friendly,
                  size: 18,
                  color: AppColors.iconColors(context),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                "Secondary Contacts ",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.title(context),
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Email List - Each email in its own row
          ...secondaryContacts.asMap().entries.map((entry) {
            final index = entry.key;
            final email = entry.value;
            final isLast = index == secondaryContacts.length - 1;

            return Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Bullet point or numbered indicator
                    Container(
                      margin: const EdgeInsets.only(top: 0, right: 12),
                      child: CircleAvatar(
                        radius: 10,
                        backgroundColor: AppColors.gradientStart.withOpacity(
                          0.2,
                        ),
                        child: Text(
                          "${index + 1}",
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: AppColors.gradientStart,
                          ),
                        ),
                      ),
                    ),
                    // Email with copy icon
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              email,
                              style: TextStyle(
                                fontSize: 14,
                                color: AppColors.title(context),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          // IconButton(
                          //   icon: Icon(
                          //     Icons.copy,
                          //     size: 18,
                          //     color: AppColors.iconColors(context),
                          //   ),
                          //   onPressed: () {
                          //     // Copy email to clipboard
                          //     _copyToClipboard(email);
                          //   },
                          //   tooltip: 'Copy email',
                          // ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (!isLast)
                  Padding(
                    padding: const EdgeInsets.only(left: 30, top: 8, bottom: 8),
                    child: Divider(
                      height: 1,
                      color: isDarkMode
                          ? Colors.grey.shade700
                          : Colors.grey.shade300,
                    ),
                  ),
              ],
            );
          }).toList(),

          // Info note
          // const SizedBox(height: 12),
          // Container(
          //   padding: const EdgeInsets.all(12),
          //   decoration: BoxDecoration(
          //     color: AppColors.iconColors(context).withOpacity(0.05),
          //     borderRadius: BorderRadius.circular(12),
          //     border: Border.all(
          //       color: AppColors.iconColors(context).withOpacity(0.1),
          //     ),
          //   ),
          //   child: Row(
          //     children: [
          //       Icon(
          //         Icons.info_outline,
          //         size: 16,
          //         color: AppColors.iconColors(context),
          //       ),
          //       const SizedBox(width: 8),
          //       Expanded(
          //         child: Text(
          //           "These are your registered secondary email addresses",
          //           style: TextStyle(
          //             fontSize: 12,
          //             color: AppColors.textSecondary(context),
          //           ),
          //         ),
          //       ),
          //     ],
          //   ),
          // ),
        ],
      ),
    );
  }

  // Add this helper method to copy text to clipboard
  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Copied: $text'),
        duration: const Duration(seconds: 2),
        backgroundColor: Colors.green,
      ),
    );
  }

  Widget _buildPersonalInfoCard(
    BuildContext context, {
    required String mobile,
    required String email,
    required String regDate,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: AppColors.cardShadow(context),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.iconColors(context).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.person_outline,
                  size: 18,
                  color: AppColors.iconColors(context),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                "Personal Information",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.title(context),
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ),
          _infoRow(
            context,
            icon: Icons.phone_outlined,
            label: "Mobile",
            value: "+91 $mobile",
          ),
          const Divider(height: 1, thickness: 0.2),
          _infoRow(
            context,
            icon: Icons.email_outlined,
            label: "Email",
            value: email,
          ),
        ],
      ),
    );
  }

  Widget _infoRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.iconColors(context).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  icon,
                  size: 18,
                  color: AppColors.iconColors(context),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.textSecondary(context),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          Text(
            value.isNotEmpty ? value : "Not Available",
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.title(context),
            ),
            textAlign: TextAlign.right,
          ),
        ],
      ),
    );
  }

  Widget _infoCard(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
    bool isMultiline = false,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.cardShadow(context),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: isMultiline
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.iconColors(context).withOpacity(0.1),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(icon, size: 20, color: AppColors.iconColors(context)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value.isNotEmpty ? value : "Not Available",
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.title(context),
                  ),
                  maxLines: isMultiline ? 3 : 1,
                  overflow: isMultiline
                      ? TextOverflow.ellipsis
                      : TextOverflow.visible,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
