import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'profile_page.dart';
import 'sidebar_page.dart';
import "package:seasense_scholar_app/core/theme/app_colors.dart";
import 'package:seasense_scholar_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:seasense_scholar_app/providers/payment_provider.dart';
import 'package:seasense_scholar_app/providers/complaint_provider.dart';
import 'package:seasense_scholar_app/providers/scholar_provider.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:seasense_scholar_app/providers/work_progress_provider.dart';
import 'package:flutter/services.dart';
import 'package:seasense_scholar_app/core/network/api_client.dart';

class DashboardPage extends StatefulWidget {
  final String userId;

  const DashboardPage({super.key, required this.userId});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _isLoading = true;
  final ApiClient _apiClient = ApiClient();
  bool _isCheckingStatus = false;

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final paymentProvider = Provider.of<PaymentProvider>(
        context,
        listen: false,
      );
      final complaintProvider = Provider.of<ComplaintProvider>(
        context,
        listen: false,
      );
      final scholarProvider = Provider.of<ScholarProvider>(
        context,
        listen: false,
      );
      final workProgressProvider = Provider.of<WorkProgressProvider>(
        context,
        listen: false,
      );

      // Load all data in parallel for better performance
      await Future.wait([
        scholarProvider.fetchScholar(),
        paymentProvider.fetchPayments(),
        complaintProvider.fetchComplaints(),
        complaintProvider.fetchComplaintCounts(),
        workProgressProvider.fetchWorkProgress(),
      ]);

      // Check scholar status after loading data
      await _checkScholarStatus();
    } catch (e) {
      print("Error loading dashboard data: $e");
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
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

  double _toDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  double _getTotalPaid() {
    final paymentProvider = Provider.of<PaymentProvider>(
      context,
      listen: false,
    );
    if (paymentProvider.payments.isNotEmpty) {
      final firstPayment = paymentProvider.payments.first;
      return _toDouble(firstPayment['tot_paid']);
    }
    return 0.0;
  }

  double _getBalanceAmount() {
    final paymentProvider = Provider.of<PaymentProvider>(
      context,
      listen: false,
    );
    if (paymentProvider.payments.isNotEmpty) {
      final firstPayment = paymentProvider.payments.first;
      return _toDouble(firstPayment['bal_amt']);
    }
    return 0.0;
  }

  String _getLastComplaintDate() {
    final complaintProvider = Provider.of<ComplaintProvider>(
      context,
      listen: false,
    );
    if (complaintProvider.complaints.isNotEmpty) {
      final complaint = complaintProvider.complaints.first;
      if (complaint['complt_reg_dt'] != null) {
        try {
          final dateTime = DateTime.parse(complaint['complt_reg_dt']);
          return DateFormat('dd MMM yyyy').format(dateTime);
        } catch (e) {
          return "";
        }
      }
    }
    return "";
  }

  String _getLastPaymentDate() {
    final paymentProvider = Provider.of<PaymentProvider>(
      context,
      listen: false,
    );
    if (paymentProvider.payments.isNotEmpty) {
      final payment = paymentProvider.payments.first;
      final paymentDate = payment['pay_dt_tm'] ?? payment['created_at'];
      if (paymentDate != null && paymentDate.toString().isNotEmpty) {
        try {
          String dateStr = paymentDate.toString();
          if (dateStr.contains(' ')) {
            dateStr = dateStr.split(' ')[0];
          }
          if (dateStr.contains('T')) {
            dateStr = dateStr.split('T')[0];
          }
          final dateTime = DateTime.parse(dateStr);
          return DateFormat('dd MMM yyyy').format(dateTime);
        } catch (e) {
          return "";
        }
      }
    }
    return "";
  }

  Future<void> _checkScholarStatus() async {
    if (_isCheckingStatus) return;

    setState(() {
      _isCheckingStatus = true;
    });

    try {
      final scholarProvider = Provider.of<ScholarProvider>(
        context,
        listen: false,
      );

      // Get the correct ID from storage - prioritize 'id' (33) over 'user_id'
      String? storedId = await scholarProvider.storage.read(key: 'id');
      String? userId = await scholarProvider.storage.read(key: 'user_id');

      print("========== CHECKING IDs ==========");
      print("Stored 'id' (use this): $storedId");
      print("Stored 'user_id': $userId");
      print("Scholar regId: ${scholarProvider.regId}");
      print("Scholar scholarId: ${scholarProvider.scholarId}");
      print("==================================");

      // Use 'id' (33) as the priority, fallback to others if not available
      String idToUse = storedId ?? userId ?? scholarProvider.regId;

      if (idToUse.isEmpty) {
        print("No valid ID found");
        setState(() {
          _isCheckingStatus = false;
        });
        return;
      }

      print("Checking scholar status for ID: $idToUse");

      final response = await _apiClient.get('/user/details/$idToUse');

      print("Scholar status response status code: ${response.statusCode}");
      print("Scholar status response data: ${response.data}");

      // Extract scholar_status from response.data
      String? scholarStatus;

      if (response.data != null) {
        final data = response.data;

        if (data is Map) {
          // Check different possible response structures
          if (data['data'] != null && data['data'] is Map) {
            scholarStatus = data['data']['scholar_status']?.toString();
          } else if (data['scholar_status'] != null) {
            scholarStatus = data['scholar_status']?.toString();
          }
          // Check in user object if present
          else if (data['user'] != null && data['user'] is Map) {
            scholarStatus = data['user']['status']?.toString();
          }
          // Check in scholar object
          else if (data['scholar'] != null && data['scholar'] is Map) {
            scholarStatus = data['scholar']['scholar_status']?.toString();
          }
        }
      }

      final isActive = scholarStatus?.toLowerCase() == "active";

      print("Scholar status: $scholarStatus, isActive: $isActive");

      if (!isActive && mounted) {
        _showDeactivationDialog();
      }
    } catch (e) {
      print("Error checking scholar status: $e");
    } finally {
      if (mounted) {
        setState(() {
          _isCheckingStatus = false;
        });
      }
    }
  }

  Future<void> _showDeactivationDialog() async {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.6),
      builder: (BuildContext context) {
        return WillPopScope(
          onWillPop: () async {
            // Prevent back button/gesture from closing the dialog
            return false;
          },
          child: Dialog(
            backgroundColor: Colors.transparent,
            elevation: 0,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isDarkMode
                      ? [const Color(0xFF1E1E1E), const Color(0xFF2A2A2A)]
                      : [Colors.white, const Color(0xFFF8F9FA)],
                ),
                borderRadius: BorderRadius.circular(30),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.3),
                    blurRadius: 30,
                    spreadRadius: 5,
                    offset: const Offset(0, 15),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Animated Icon Section - RED THEME
                  Container(
                    margin: const EdgeInsets.only(top: 30),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFDC2626), Color(0xFFB91C1C)],
                      ),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.red.withOpacity(0.4),
                          blurRadius: 20,
                          spreadRadius: 5,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.warning_amber_rounded,
                      color: Colors.white,
                      size: 50,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Title
                  Text(
                    'Account Deactivated',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: isDarkMode
                          ? Colors.white
                          : const Color(0xFFDC2626),
                      letterSpacing: 0.5,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),

                  // Red Divider
                  Container(
                    width: 60,
                    height: 3,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFDC2626), Color(0xFFB91C1C)],
                      ),
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Content
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      'Your account has been deactivated. Please contact support for more information.',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        color: isDarkMode
                            ? Colors.white70
                            : const Color(0xFF666666),
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  // const SizedBox(height: 24),

                  // // Support Info Box
                  // Container(
                  //   margin: const EdgeInsets.symmetric(horizontal: 24),
                  //   padding: const EdgeInsets.all(16),
                  //   decoration: BoxDecoration(
                  //     gradient: LinearGradient(
                  //       begin: Alignment.topLeft,
                  //       end: Alignment.bottomRight,
                  //       colors: [
                  //         const Color(0xFFDC2626).withOpacity(0.1),
                  //         const Color(0xFFB91C1C).withOpacity(0.05),
                  //       ],
                  //     ),
                  //     borderRadius: BorderRadius.circular(15),
                  //     border: Border.all(
                  //       color: const Color(0xFFDC2626).withOpacity(0.3),
                  //       width: 1,
                  //     ),
                  //   ),
                  //   child: Row(
                  //     children: [
                  //       Container(
                  //         padding: const EdgeInsets.all(8),
                  //         decoration: BoxDecoration(
                  //           color: const Color(0xFFDC2626).withOpacity(0.15),
                  //           borderRadius: BorderRadius.circular(10),
                  //         ),
                  //         child: const Icon(
                  //           Icons.support_agent,
                  //           size: 18,
                  //           color: Color(0xFFDC2626),
                  //         ),
                  //       ),
                  //       const SizedBox(width: 12),
                  //       Expanded(
                  //         child: Text(
                  //           'Contact support: support@seasense.in',
                  //           style: TextStyle(
                  //             fontSize: 12,
                  //             fontWeight: FontWeight.w500,
                  //             color: isDarkMode ? Colors.white70 : const Color(0xFF444444),
                  //           ),
                  //         ),
                  //       ),
                  //     ],
                  //   ),
                  // ),
                  // const SizedBox(height: 30),

                  // OK Button
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 20,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: () async {
                              Navigator.pop(context);
                              await _performLogout();
                            },
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              backgroundColor: const Color(0xFFDC2626),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                              ),
                              elevation: 0,
                            ),
                            child: const Text(
                              'OK',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1,
                              ),
                            ),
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
      },
    );
  }

  Future<void> _performLogout() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    BuildContext? dialogContext;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        dialogContext = context;
        return const PopScope(
          canPop: false,
          child: Center(child: CircularProgressIndicator()),
        );
      },
    );

    try {
      await authProvider.logout();

      if (dialogContext != null && Navigator.canPop(dialogContext!)) {
        Navigator.pop(dialogContext!);
      }

      if (context.mounted && Navigator.canPop(context)) {
        Navigator.pop(context);
      }
    } catch (e) {
      print('Logout error: $e');
      if (dialogContext != null && Navigator.canPop(dialogContext!)) {
        Navigator.pop(dialogContext!);
      }

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error during logout: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Add this line to fix status bar color
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Theme.of(context).brightness == Brightness.dark
            ? Brightness.light
            : Brightness.dark,
        statusBarBrightness: Theme.of(context).brightness == Brightness.dark
            ? Brightness.dark
            : Brightness.light,
      ),
    );

    final authProvider = Provider.of<AuthProvider>(context);
    final paymentProvider = Provider.of<PaymentProvider>(context);
    final complaintProvider = Provider.of<ComplaintProvider>(context);
    final scholarProvider = Provider.of<ScholarProvider>(context);

    final pendingComplaints = complaintProvider.pendingCount;
    final resolvedComplaints = complaintProvider.resolvedCount;
    final totalPaid = _getTotalPaid();
    final balanceAmount = _getBalanceAmount();
    final lastComplaintDate = _getLastComplaintDate();
    final lastPaymentDate = _getLastPaymentDate();

    // Get last complaint text
    String lastComplaintText = "No complaints yet";
    if (complaintProvider.complaints.isNotEmpty) {
      final complaint = complaintProvider.complaints.first;
      lastComplaintText = complaint['complaint'] ?? '';
      if (lastComplaintText.length > 50) {
        lastComplaintText = '${lastComplaintText.substring(0, 25)}...';
      }
    }

    // Get last payment text
    String lastPaymentText = "No payments yet";
    if (paymentProvider.payments.isNotEmpty) {
      final payment = paymentProvider.payments.first;
      final amount = _toDouble(payment['pay_received']);
      // final paymentMode = payment['bank']?['bank_nm'] ?? 'Payment';
      lastPaymentText = "₹${NumberFormat('#,##0').format(amount)}";
      // lastPaymentText = "₹${NumberFormat('#,##0').format(amount)} - $paymentMode";
    }

    final scholarName = scholarProvider.name.isNotEmpty
        ? scholarProvider.name
        : widget.userId;
    final scholarId = scholarProvider.scholarId.isNotEmpty
        ? scholarProvider.scholarId
        : widget.userId;
    final companyName = scholarProvider.companyName.isNotEmpty
        ? scholarProvider.companyName
        : "Sea Sense Interdisciplinary Research and IT Solution (OPC) Pvt. Ltd.";

    return PopScope(
      canPop: true, // Allow back navigation
      onPopInvoked: (didPop) {
        // Don't do anything here - let normal back navigation happen
        // This empty callback prevents any custom behavior
      },
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: AppColors.background(context),
        drawer: SidebarPage(userId: widget.userId),
        drawerEnableOpenDragGesture: false, // Disable swipe gesture
        body: Column(
          children: [
            _buildHeader(companyName, scholarProvider),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: RefreshIndicator(
                  onRefresh: _loadDashboardData,
                  child: _isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : ListView(
                          children: [
                            _buildWelcomeChip(context, scholarName, scholarId),
                            const SizedBox(height: 15),
                            Text(
                              "Overview",
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: AppColors.title(context),
                              ),
                            ),
                            const SizedBox(height: 15),
                            Row(
                              children: [
                                Expanded(
                                  child: PremiumDashboardStatCard(
                                    title: "Pending Complaints",
                                    value: pendingComplaints == 0
                                        ? "Not updated"
                                        : pendingComplaints.toString(),
                                    icon: Icons.pending_actions,
                                    accentColor: const Color(0xFFE57373),
                                    subtitle: pendingComplaints > 0
                                        ? "${pendingComplaints} pending"
                                        : "No pending complaints",
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: PremiumDashboardStatCard(
                                    title: "Resolved Complaints",
                                    // value: resolvedComplaints.toString(),
                                    value: resolvedComplaints == 0
                                        ? "Not updated"
                                        : resolvedComplaints.toString(),
                                    icon: Icons.check_circle,
                                    accentColor: const Color(0xFF4CAF50),
                                    subtitle: resolvedComplaints > 0
                                        ? "${resolvedComplaints} resolved"
                                        : "No resolved complaints",
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: PremiumDashboardStatCard(
                                    title: "Balance Amount",
                                    value: balanceAmount > 0
                                        ? "₹ ${NumberFormat('#,##0').format(balanceAmount)}"
                                        : "Amount paid",
                                    icon: Icons.account_balance,
                                    accentColor: const Color(0xFFFF9800),
                                    subtitle: balanceAmount > 0
                                        ? "Amount due"
                                        : "No balance due",
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: PremiumDashboardStatCard(
                                    title: "Total Paid",
                                    value:
                                        "₹ ${NumberFormat('#,##0').format(totalPaid)}",
                                    icon: Icons.account_balance_wallet,
                                    accentColor: const Color(0xFF3F51B5),
                                    subtitle: totalPaid > 0
                                        ? "Total amount paid"
                                        : "No payments made",
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 25),
                            _buildWorkProgressCard(context),
                            const SizedBox(height: 25),
                            _buildRecentActivity(
                              context,
                              lastComplaintText,
                              lastComplaintDate,
                              lastPaymentText,
                              lastPaymentDate,
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(String companyName, ScholarProvider scholarProvider) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final profileImageUrl = scholarProvider.scholarProfileImage;
    final companyLogoUrl = scholarProvider.companyLogo;

    return Container(
      height: 160,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(35)),
        boxShadow: [
          BoxShadow(
            color: isDarkMode
                ? Colors.black.withOpacity(0.3)
                : Colors.black.withOpacity(0.1),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            top: 50,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                GestureDetector(
                  onTap: () {
                    _scaffoldKey.currentState?.openDrawer();
                  },
                  child: Image.asset(
                    "assets/images/menu.png",
                    height: 25,
                    // color: isDarkMode ? Colors.white : AppColors.primary,
                  ),
                ),
                GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ProfilePage()),
                    );
                  },
                  child: CircleAvatar(
                    radius: 24,
                    backgroundColor: isDarkMode
                        ? const Color(0xFF2A2A2A)
                        : const Color(0xFFF3F5FF),
                    child: ClipOval(
                      child: profileImageUrl.isNotEmpty
                          ? CachedNetworkImage(
                              imageUrl: profileImageUrl,
                              width: 48,
                              height: 48,
                              fit: BoxFit.cover,
                              placeholder: (context, url) => Icon(
                                Icons.person,
                                color: isDarkMode
                                    ? const Color(0xFF6B8CFF)
                                    : const Color(0xFF0E4C99),
                                size: 20,
                              ),
                              errorWidget: (context, url, error) => Icon(
                                Icons.person,
                                color: isDarkMode
                                    ? const Color(0xFF6B8CFF)
                                    : const Color(0xFF0E4C99),
                                size: 20,
                              ),
                            )
                          : Icon(
                              Icons.person,
                              color: isDarkMode
                                  ? const Color(0xFF6B8CFF)
                                  : const Color(0xFF0E4C99),
                              size: 20,
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: 60,
            left: 0,
            right: 0,
            child: Column(
              children: [
                companyLogoUrl.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: companyLogoUrl,
                        width: 150,
                        fit: BoxFit.contain,
                        placeholder: (context, url) => Image.asset(
                          "assets/images/seasense-logo.png",
                          height: 30,
                        ),
                        errorWidget: (context, url, error) => Image.asset(
                          "assets/images/seasense-logo.png",
                          height: 30,
                        ),
                      )
                    : Image.asset(
                        "assets/images/seasense-logo.png",
                        height: 30,
                      ),
                const SizedBox(height: 20),
                Text(
                  companyName,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: isDarkMode
                        ? const Color(0xFF6B8CFF)
                        : const Color(0xFF0E4C99),
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWelcomeChip(
    BuildContext context,
    String scholarName,
    String scholarId,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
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
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.iconColors(context).withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.school,
              color: AppColors.iconColors(context),
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Welcome, $scholarName!",
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.title(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  scholarId,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWorkProgressCard(BuildContext context) {
    final workProgressProvider = Provider.of<WorkProgressProvider>(context);
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    // Don't show anything while loading initially
    if (workProgressProvider.isLoading) {
      return const SizedBox.shrink(); // Hide loading indicator, or keep it if you prefer
      // If you want to show loading indicator, use this instead:
      // return Container(
      //   padding: const EdgeInsets.all(22),
      //   decoration: BoxDecoration(
      //     borderRadius: BorderRadius.circular(26),
      //     color: AppColors.card(context),
      //     boxShadow: [
      //       BoxShadow(
      //         color: AppColors.cardShadow(context),
      //         blurRadius: 25,
      //         offset: const Offset(0, 12),
      //       ),
      //     ],
      //   ),
      //   child: const Center(child: CircularProgressIndicator()),
      // );
    }

    // Check if there's actual data
    final hasValidData =
        workProgressProvider.workProgress != null &&
        (workProgressProvider.progressPercentage > 0 ||
            workProgressProvider.latestNote.isNotEmpty);

    // If no valid data, don't show the card
    if (!hasValidData) {
      return const SizedBox.shrink();
    }

    // If there's an error but we still have some data, show it with warning
    if (workProgressProvider.error != null && hasValidData) {
      // Still show data but with a small warning indicator? Or just show data
      // For now, we'll show the data anyway
    }

    final progressPercentage = workProgressProvider.progressPercentage
        .toDouble();
    final latestNote = workProgressProvider.latestNote;
    final lastUpdateDate = workProgressProvider.lastUpdateDate;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        color: AppColors.card(context),
        boxShadow: [
          BoxShadow(
            color: AppColors.cardShadow(context),
            blurRadius: 25,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                      Icons.work_outline,
                      color: AppColors.iconColors(context),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    "Work Progress",
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.3,
                      color: AppColors.title(context),
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppColors.gradientStart, AppColors.gradientEnd],
                  ),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Text(
                  "${progressPercentage.toInt()}%",
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 26),
          ClipRRect(
            borderRadius: BorderRadius.circular(30),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: progressPercentage / 100),
              duration: const Duration(seconds: 2),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) {
                return Stack(
                  children: [
                    Container(
                      height: 14,
                      color: isDarkMode
                          ? Colors.grey.shade800
                          : Colors.grey.shade200,
                    ),
                    FractionallySizedBox(
                      widthFactor: value,
                      child: Container(
                        height: 14,
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppColors.gradientStart,
                              AppColors.gradientEnd,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Icon(
                progressPercentage >= 100
                    ? Icons.check_circle
                    : progressPercentage >= 70
                    ? Icons.auto_awesome
                    : Icons.timeline,
                size: 16,
                color: progressPercentage >= 100
                    ? Colors.green
                    : progressPercentage >= 70
                    ? Colors.orange
                    : AppColors.textSecondary(context),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  progressPercentage >= 100
                      ? "Project completed successfully!"
                      : progressPercentage >= 70
                      ? "Almost there! Great progress made."
                      : "Work in progress - Stay on track!",
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary(context),
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDarkMode
                  ? Colors.grey.shade800.withOpacity(0.3)
                  : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isDarkMode ? Colors.grey.shade700 : Colors.grey.shade300,
                width: 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.note_alt,
                      size: 18,
                      color: AppColors.iconColors(context),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      "Latest Update",
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.title(context),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  latestNote.isNotEmpty ? latestNote : "No updates available",
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary(context),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.calendar_today,
                      size: 12,
                      color: AppColors.textSecondary(context),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      lastUpdateDate.isNotEmpty
                          ? "Last updated: ${_formatDate(lastUpdateDate)}"
                          : "No date available",
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentActivity(
    BuildContext context,
    String lastComplaintText,
    String lastComplaintDate,
    String lastPaymentText,
    String lastPaymentDate,
  ) {
    // Check if there are complaints
    bool hasComplaints =
        lastComplaintText.isNotEmpty && lastComplaintDate.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle(context, "Recent Activity", Icons.history_rounded),
        const SizedBox(height: 16),
        // Only show complaint tile if it exists
        if (hasComplaints)
          _buildActivityTile(
            context,
            "Last Complaint",
            lastComplaintText,
            lastComplaintDate.isNotEmpty ? lastComplaintDate : "",
            Icons.description_rounded,
            const Color(0xFF4CAF50),
          ),
        // Always show payment tile
        _buildActivityTile(
          context,
          "Recent Payment",
          lastPaymentText,
          lastPaymentDate.isNotEmpty ? lastPaymentDate : "",
          Icons.payment_rounded,
          const Color(0xFF2A3B7C),
        ),
      ],
    );
  }

  Widget _buildActivityTile(
    BuildContext context,
    String title,
    String subtitle,
    String time,
    IconData icon,
    Color color,
  ) {
    return Container(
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
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                    color: AppColors.title(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary(context),
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Text(
            time,
            style: TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary(context).withOpacity(0.8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(BuildContext context, String title, IconData icon) {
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
          ),
        ),
      ],
    );
  }
}

// Keep all your stat card classes (StatCard, ActionCard, PremiumDashboardStatCard, GlassmorphicDashboardStatCard)
// as they are in your original code

// Keep all your StatCard, ActionCard, PremiumDashboardStatCard classes as they are
// ... (rest of your stat card classes remain unchanged)

// =============================
// STAT CARD (Updated for dark mode)
// =============================

class StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const StatCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.cardShadow(context),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 30),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppColors.title(context),
            ),
          ),
          Text(
            title,
            style: TextStyle(color: AppColors.textSecondary(context)),
          ),
        ],
      ),
    );
  }
}

// =============================
// ACTION CARD (Updated for dark mode)
// =============================

class ActionCard extends StatelessWidget {
  final String title;
  final IconData icon;

  const ActionCard({super.key, required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.cardShadow(context),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {},
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 28, color: AppColors.iconColors(context)),
            const SizedBox(height: 8),
            Text(
              title,
              style: TextStyle(color: AppColors.textPrimary(context)),
            ),
          ],
        ),
      ),
    );
  }
}

// Premium Dashboard Stat Card with animations and enhanced design
enum Trend { up, down, stable }

class PremiumDashboardStatCard extends StatefulWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color accentColor;
  final VoidCallback? onTap;
  final String? subtitle;
  final bool showBorder;
  final Gradient? backgroundGradient;

  const PremiumDashboardStatCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.accentColor,
    this.onTap,
    this.subtitle,
    this.showBorder = false,
    this.backgroundGradient,
  });

  @override
  State<PremiumDashboardStatCard> createState() =>
      _PremiumDashboardStatCardState();
}

class _PremiumDashboardStatCardState extends State<PremiumDashboardStatCard>
    with SingleTickerProviderStateMixin {
  bool _isHovered = false;
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.98).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    final cardColor = isDarkMode ? Colors.grey[900] : Colors.white;
    final shadowColor = isDarkMode
        ? Colors.black.withOpacity(0.3)
        : Colors.grey.withOpacity(0.1);

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTapDown: (_) => _animationController.forward(),
        onTapUp: (_) => _animationController.reverse(),
        onTapCancel: () => _animationController.reverse(),
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: _scaleAnimation,
          builder: (context, child) {
            return Transform.scale(
              scale: _scaleAnimation.value,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                height: 120,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient:
                      widget.backgroundGradient ??
                      (widget.showBorder
                          ? null
                          : LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: isDarkMode
                                  ? [
                                      widget.accentColor.withOpacity(0.15),
                                      widget.accentColor.withOpacity(0.05),
                                    ]
                                  : [
                                      widget.accentColor.withOpacity(0.08),
                                      cardColor!,
                                    ],
                            )),
                  color: !widget.showBorder && widget.backgroundGradient == null
                      ? cardColor
                      : null,
                  borderRadius: BorderRadius.circular(20),
                  border: widget.showBorder
                      ? Border.all(
                          color: widget.accentColor.withOpacity(0.3),
                          width: 1.5,
                        )
                      : null,
                  boxShadow: _isHovered
                      ? [
                          BoxShadow(
                            color: widget.accentColor.withOpacity(0.25),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                            spreadRadius: 2,
                          ),
                          BoxShadow(
                            color: shadowColor,
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : [
                          BoxShadow(
                            color: shadowColor,
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Top Row: Icon and Value side by side
                    Row(
                      mainAxisAlignment:
                          MainAxisAlignment.start, // Changed to start
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Icon Section
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                widget.accentColor,
                                widget.accentColor.withOpacity(0.7),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: widget.accentColor.withOpacity(0.3),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Icon(
                            widget.icon,
                            size: 22,
                            color: Colors.white,
                          ),
                        ),

                        // Spacer to push value to center
                        const Spacer(),

                        // Value - Centered
                        Text(
                          widget.value,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: isDarkMode ? Colors.white : Colors.black87,
                            letterSpacing: -0.5,
                            height: 1.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                        ),

                        // Spacer to balance the layout (optional, removes if you want value exactly centered)
                        const Spacer(),
                      ],
                    ),

                    // Bottom Section: Title and Subtitle - Centered
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Title / Label
                        Text(
                          widget.title,
                          style: TextStyle(
                            fontSize: 13,
                            color: isDarkMode
                                ? Colors.grey[400]
                                : Colors.grey[600],
                            fontWeight: FontWeight.w500,
                            letterSpacing: 0.3,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        // Optional Subtitle
                        if (widget.subtitle != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            widget.subtitle!,
                            style: TextStyle(
                              fontSize: 10,
                              color: isDarkMode
                                  ? Colors.grey[500]
                                  : Colors.grey[500],
                              fontWeight: FontWeight.w400,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

// Custom painter for background pattern
class _CardPatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withOpacity(0.05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    const spacing = 20.0;
    for (double i = -size.height; i < size.width + size.height; i += spacing) {
      canvas.drawLine(
        Offset(i, 0),
        Offset(i - size.height, size.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// Alternative premium design with glass morphism effect
class GlassmorphicDashboardStatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  const GlassmorphicDashboardStatCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDarkMode
                ? [
                    Colors.grey.shade800.withOpacity(0.9),
                    Colors.grey.shade900.withOpacity(0.7),
                  ]
                : [
                    Colors.white.withOpacity(0.9),
                    Colors.white.withOpacity(0.7),
                  ],
          ),
          border: Border.all(
            color: isDarkMode
                ? Colors.grey.shade700.withOpacity(0.3)
                : Colors.white.withOpacity(0.3),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.2),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              value,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: color.withOpacity(0.9),
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: TextStyle(
                fontSize: 14,
                color: isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
