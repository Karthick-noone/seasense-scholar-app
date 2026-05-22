import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../../../providers/complaint_provider.dart';
import '../../../../core/theme/app_colors.dart';
import 'dart:async';
import '../../../../providers/scholar_provider.dart';

class ComplaintPage extends StatefulWidget {
  const ComplaintPage({super.key});

  @override
  State<ComplaintPage> createState() => _ComplaintPageState();
}

class _ComplaintPageState extends State<ComplaintPage> {
  final TextEditingController _complaintController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  Timer? _debounce;
  bool _showSuccessToast = false;
  String _successMessage = '';

  // Modal states
  bool _showRegisterModal = false;
  final bool _showReplyModal = false;
  bool _showRatingModal = false;
  final bool _showViewModal = false;
  bool _showDeleteConfirm = false;
  bool _showMinLengthError = false;
  bool _showMaxLengthError = false;
  bool _isSubmitting = false;

  Map<String, dynamic>? _selectedComplaint;
  int? _selectedComplaintId;
  String _selectedRating = '';

  @override
  void initState() {
    super.initState();
    _initializeComplaintPage();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _complaintController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _initializeComplaintPage() async {
    final provider = Provider.of<ComplaintProvider>(context, listen: false);
    await provider.fetchComplaints();
    await provider.fetchComplaintCounts();
  }

  void _showToast(String message) {
    setState(() {
      _successMessage = message;
      _showSuccessToast = true;
    });
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() {
          _showSuccessToast = false;
        });
      }
    });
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

  void _showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _submitComplaint(String complaintText) async {
    if (_isSubmitting) return;

    setState(() {
      _isSubmitting = true;
    });

    try {
      // Get scholar provider to access scholar data
      final scholarProvider = Provider.of<ScholarProvider>(
        context,
        listen: false,
      );

      // Method 1: Get from ScholarProvider (cleanest way)
      String? regId = scholarProvider.regId; // This gets id from scholar
      String? userId =
          scholarProvider.scholarId; // This gets user_id from scholar

      print("📝 From ScholarProvider - reg_id: $regId");
      print("📝 From ScholarProvider - user_id: $userId");

      // Method 2: Fallback to direct storage if provider doesn't have data
      if (regId == null || regId.isEmpty) {
        regId = await _storage.read(key: 'reg_id');
        print("📝 From storage reg_id: $regId");
      }

      if (userId == null || userId.isEmpty) {
        userId = await _storage.read(key: 'user_id');
        print("📝 From storage user_id: $userId");
      }

      // Method 3: Try to get from scholar JSON in storage
      if ((regId == null || regId.isEmpty) ||
          (userId == null || userId.isEmpty)) {
        final scholarJson = await _storage.read(key: 'scholar');
        if (scholarJson != null) {
          final scholarData = json.decode(scholarJson);
          regId ??= scholarData['id']?.toString();
          regId ??= scholarData['reg_id']?.toString();
          userId ??= scholarData['user_id']?.toString();
          print("📝 From scholar JSON - reg_id: $regId, user_id: $userId");
        }
      }

      // Validate we have required data
      if (regId == null || regId.isEmpty) {
        _showErrorSnackBar(
          'Registration ID not found. Please logout and login again.',
        );
        setState(() => _isSubmitting = false);
        return;
      }

      if (userId == null || userId.isEmpty) {
        _showErrorSnackBar('User ID not found. Please logout and login again.');
        setState(() => _isSubmitting = false);
        return;
      }

      // Prepare data according to API expectations
      final complaintData = {
        'complaint': complaintText,
        'reg_id': regId,
        'user_id': userId,
        'complt_reg_dt': DateFormat('yyyy-MM-dd').format(DateTime.now()),
      };

      print("📝 Final complaint data being sent: $complaintData");

      final provider = Provider.of<ComplaintProvider>(context, listen: false);
      final success = await provider.addComplaint(complaintData);

      if (mounted) {
        if (success) {
          _showMessage('Complaint submitted successfully!', isError: false);
          _complaintController.clear();
          setState(() {
            _showMinLengthError = false;
            _showMaxLengthError = false;
          });
        } else {
          _showErrorSnackBar(provider.error ?? 'Failed to submit complaint');
        }
      }
    } catch (e) {
      print("❌ Error submitting complaint: $e");
      if (mounted) {
        _showErrorSnackBar('Error: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  Future<void> _deleteComplaint() async {
    if (_selectedComplaintId == null) return;

    final provider = Provider.of<ComplaintProvider>(context, listen: false);
    final success = await provider.removeComplaint(_selectedComplaintId!);

    if (success) {
      _showMessage('Complaint deleted successfully!', isError: false);
      setState(() {
        _showDeleteConfirm = false;
        _selectedComplaintId = null;
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to delete complaint')),
      );
    }
  }

  Future<void> _updateRating() async {
    if (_selectedComplaint == null || _selectedRating.isEmpty) return;

    final ratingMap = {
      'excellent': 5,
      'great': 4,
      'good': 3,
      'average': 2,
      'bad': 1,
    };

    final provider = Provider.of<ComplaintProvider>(context, listen: false);
    final success = await provider.rateComplaint(
      _selectedComplaint!['id'],
      ratingMap[_selectedRating] ?? 0,
    );

    if (success) {
      _showMessage(
        'Thank you for rating as ${_selectedRating.toUpperCase()}!',
        isError: false,
      );
      setState(() {
        _showRatingModal = false;
        _selectedRating = '';
      });
    }
  }

  String _getShortDescription(String description) {
    if (description.length <= 25) return description;
    return '${description.substring(0, 22)}...';
  }

 

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final provider = Provider.of<ComplaintProvider>(context);
    // Add these with your other state variables

    return Scaffold(
      backgroundColor: AppColors.background(context),
      appBar: AppBar(
        title: const Text(
          'My Complaints',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppColors.primary,
        centerTitle: true,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.white, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            child: Material(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(30),
              child: InkWell(
                onTap: () =>
                    _showRegisterComplaintDialog(), // Changed this line
                borderRadius: BorderRadius.circular(30),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      Icon(Icons.add, color: Colors.white, size: 18),
                      SizedBox(width: 4),
                      Text(
                        'New',
                        style: TextStyle(color: Colors.white, fontSize: 14),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          RefreshIndicator(
            onRefresh: () async {
              await provider.fetchComplaints();
              await provider.fetchComplaintCounts();
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // Stats Cards - Horizontal Scroll
                  SizedBox(
                    height: 85, // Reduced from 100 to fit the content better
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      children: [
                        _StatCard(
                          title: 'Total',
                          value: provider.totalComplaints,
                          icon: Icons.description,
                          color: Colors.blue,
                          isDarkMode: isDarkMode,
                        ),
                        _StatCard(
                          title: 'Pending',
                          value: provider.pendingCount,
                          icon: Icons.pending_actions,
                          color: Colors.orange,
                          isDarkMode: isDarkMode,
                        ),
                        _StatCard(
                          title: 'In Progress',
                          value: provider.inProgressCount,
                          icon: Icons.info_rounded,
                          color: Colors.purple,
                          isDarkMode: isDarkMode,
                        ),
                        _StatCard(
                          title: 'Resolved',
                          value: provider.resolvedCount,
                          icon: Icons.check_circle,
                          color: Colors.green,
                          isDarkMode: isDarkMode,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Search Bar
                  Container(
                    decoration: BoxDecoration(
                      color: isDarkMode
                          ? const Color(0xFF1E1E1E)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        // Filter Chips
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _FilterChip(
                                label: 'All',
                                isSelected: provider.filterStatus == 'all',
                                onSelected: () =>
                                    provider.setFilterStatus('all'),
                              ),
                              _FilterChip(
                                label: 'Pending',
                                isSelected: provider.filterStatus == 'pending',
                                onSelected: () =>
                                    provider.setFilterStatus('pending'),
                              ),
                              _FilterChip(
                                label: 'In Progress',
                                isSelected:
                                    provider.filterStatus == 'in_progress',
                                onSelected: () =>
                                    provider.setFilterStatus('in_progress'),
                              ),
                              _FilterChip(
                                label: 'Resolved',
                                isSelected: provider.filterStatus == 'resolved',
                                onSelected: () =>
                                    provider.setFilterStatus('resolved'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        // Search Field
                        TextField(
                          controller: _searchController,
                          decoration: InputDecoration(
                            hintText: 'Search complaints...',
                            prefixIcon: const Icon(Icons.search, size: 20),
                            suffixIcon: provider.searchTerm.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.close, size: 18),
                                    onPressed: () {
                                      _searchController.clear();
                                      provider.clearSearch();
                                    },
                                  )
                                : null,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide.none,
                            ),
                            filled: true,
                            fillColor: isDarkMode
                                ? const Color(0xFF2A2A2A)
                                : Colors.grey.shade100,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                          ),
                          onChanged: (value) {
                            if (_debounce?.isActive ?? false) {
                              _debounce?.cancel();
                            }
                            _debounce = Timer(
                              const Duration(milliseconds: 500),
                              () {
                                provider.setSearchTerm(value);
                              },
                            );
                          },
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Complaints List
                  if (provider.isLoading)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(40),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  else if (provider.complaints.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(30),
                      alignment: Alignment.center,
                      child: Column(
                        children: [
                          Icon(
                            Icons.message,
                            size: 64,
                            color: Colors.grey.shade400,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'No complaints found',
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Tap + New button to register a new complaint',
                            style: TextStyle(
                              color: Colors.grey.shade500,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: provider.complaints.length,
                      itemBuilder: (context, index) {
                        final complaint = provider.complaints[index];
                        final startEntry =
                            (provider.currentPage - 1) * provider.rowsPerPage;
                        final slNo = startEntry + index + 1;
                        return _ComplaintCard(
                          slNo: slNo,
                          ticketId: complaint['ticket_id'] ?? 'N/A',
                          complaint: complaint['complaint'] ?? '',
                          date: complaint['complt_reg_dt'] != null
                              ? DateFormat('dd MMM yyyy').format(
                                  DateTime.parse(
                                    complaint['complt_reg_dt'],
                                  ),
                                )
                              : 'N/A',
                          status: complaint['status'] ?? 'Pending',
                          hasReply:
                              complaint['reply_content'] != null &&
                              complaint['reply_content'].toString().isNotEmpty,
                          replyContent: complaint['reply_content'],
                          replyDate: complaint['reply_dt'],
                          rating: complaint['ratings'],
                          isDeletable: complaint['reply_content'] == null,
                          onView: () => _showViewModalDialog(complaint),
                          onViewReply: () => _showReplyModalDialog(complaint),
                          onRate: () => _showRatingModalDialog(complaint),
                          onDelete: () {
                            setState(() {
                              _selectedComplaintId = complaint['id'];
                            });
                            _showDeleteConfirmDialog();
                          },
                          isDarkMode: isDarkMode,
                        );
                      },
                    ),

                  const SizedBox(height: 16),

                  // Pagination
                  // if (provider.totalPages > 1)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isDarkMode
                            ? const Color(0xFF1E1E1E)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              // Rows per page
                              Row(
                                children: [
                                  const Text('Rows:'),
                                  const SizedBox(width: 8),
                                  DropdownButton<int>(
                                    value: provider.rowsPerPage,
                                    items: [5, 10, 25, 50].map((value) {
                                      return DropdownMenuItem(
                                        value: value,
                                        child: Text(value.toString()),
                                      );
                                    }).toList(),
                                    onChanged: (value) {
                                      if (value != null) {
                                        provider.setRowsPerPage(value);
                                      }
                                    },
                                  ),
                                ],
                              ),
                              // Page info
                              Text(
                                '${provider.currentPage} / ${provider.totalPages}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              // Navigation buttons
                              Row(
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.chevron_left),
                                    onPressed: provider.currentPage > 1
                                        ? () => provider.goToPage(
                                            provider.currentPage - 1,
                                          )
                                        : null,
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.chevron_right),
                                    onPressed:
                                        provider.currentPage <
                                            provider.totalPages
                                        ? () => provider.goToPage(
                                            provider.currentPage + 1,
                                          )
                                        : null,
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Showing ${(provider.currentPage - 1) * provider.rowsPerPage + 1} to ${(provider.currentPage * provider.rowsPerPage).clamp(0, provider.totalCount)} of ${provider.totalCount} entries',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Success Toast
          if (_showSuccessToast)
            Positioned(
              bottom: 20,
              left: 20,
              right: 20,
              child: Material(
                elevation: 4,
                borderRadius: BorderRadius.circular(8),
                color: Colors.green,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.check_circle,
                        color: Colors.white,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _successMessage,
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // Register Complaint Modal
          if (_showRegisterModal)
            Dialog(
              backgroundColor: AppColors.card(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              elevation: 0,
              child: Container(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'New Complaint',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppColors.title(context),
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.close,
                            color: AppColors.textSecondary(context),
                          ),
                          onPressed: () =>
                              setState(() => _showRegisterModal = false),
                        ),
                      ],
                    ),
                    Divider(color: AppColors.divider(context)),
                    const SizedBox(height: 8),
                    Text(
                      'Description',
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _complaintController,
                      maxLines: 5,
                      maxLength: 500,
                      style: TextStyle(color: AppColors.textPrimary(context)),
                      decoration: InputDecoration(
                        hintText: 'Please provide detailed information...',
                        hintStyle: TextStyle(
                          color: AppColors.textSecondary(context),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                            color: _showMinLengthError || _showMaxLengthError
                                ? Colors.red
                                : AppColors.border(context),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                            color: _showMinLengthError || _showMaxLengthError
                                ? Colors.red
                                : AppColors.border(context),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(
                            color: AppColors.primary,
                          ),
                        ),
                        errorBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Colors.red),
                        ),
                        focusedErrorBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Colors.red),
                        ),
                        counterText: "",
                        fillColor: isDarkMode
                            ? Colors.grey.shade900
                            : Colors.white,
                        filled: true,
                      ),
                      autofocus: true,
                      onChanged: (value) {
                        setState(() {
                          // Reset errors when user starts typing
                          if (_showMinLengthError && value.length >= 20) {
                            _showMinLengthError = false;
                          }
                          if (_showMaxLengthError && value.length <= 500) {
                            _showMaxLengthError = false;
                          }
                        });
                      },
                    ),
                    const SizedBox(height: 4),
                    // Custom character counter with color indicator
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        '${_complaintController.text.length}/500',
                        style: TextStyle(
                          fontSize: 12,
                          color: _complaintController.text.length > 500
                              ? Colors.red
                              : (_complaintController.text.length < 20 &&
                                        _complaintController.text.isNotEmpty
                                    ? Colors.orange
                                    : AppColors.textSecondary(context)),
                        ),
                      ),
                    ),
                    // Error message for min length (shown inside modal)
                    if (_showMinLengthError)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Row(
                            children: [
                              Icon(
                                Icons.error_outline,
                                size: 14,
                                color: Colors.orange,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  'Complaint must be at least 20 characters',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.orange,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    // Error message for max length (shown inside modal)
                    if (_showMaxLengthError)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Row(
                            children: [
                              Icon(
                                Icons.error_outline,
                                size: 14,
                                color: Colors.red,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  'Complaint must be at most 500 characters',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.red,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline,
                            color: AppColors.primary,
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'All complaints are confidential',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () =>
                              setState(() => _showRegisterModal = false),
                          child: Text(
                            'Cancel',
                            style: TextStyle(
                              color: AppColors.textSecondary(context),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: () async {
                            final complaintText = _complaintController.text
                                .trim();

                            // Reset errors
                            setState(() {
                              _showMinLengthError = false;
                              _showMaxLengthError = false;
                            });

                            // Validate before submitting
                            if (complaintText.isEmpty) {
                              setState(() {
                                _showMinLengthError = true;
                              });
                              return;
                            }

                            if (complaintText.length < 20) {
                              setState(() {
                                _showMinLengthError = true;
                              });
                              return; // Don't close modal
                            }

                            if (complaintText.length > 500) {
                              setState(() {
                                _showMaxLengthError = true;
                              });
                              return; // Don't close modal
                            }

                            // If validation passes, proceed with submission
                            final scholar = await _storage.read(key: 'scholar');
                            final scholarData = scholar != null
                                ? json.decode(scholar)
                                : null;

                            final provider = Provider.of<ComplaintProvider>(
                              context,
                              listen: false,
                            );
                            final success = await provider.addComplaint({
                              'complaint': complaintText,
                              'reg_id': scholarData?['id'],
                              'user_id': scholarData?['user_id'],
                              'complt_reg_dt': DateFormat(
                                'yyyy-MM-dd',
                              ).format(DateTime.now()),
                            });

                            if (success) {
                              _showMessage(
                                'Complaint submitted successfully!',
                                isError: false,
                              );
                              setState(() {
                                _showRegisterModal = false;
                                _complaintController.clear();
                                _showMinLengthError = false;
                                _showMaxLengthError = false;
                              });
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Failed to submit complaint'),
                                ),
                              );
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: const Text('Submit'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _showRegisterComplaintDialog() {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    // Reset controllers and errors when opening dialog
    _complaintController.clear();
    _showMinLengthError = false;
    _showMaxLengthError = false;

    showDialog(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black.withOpacity(0.6),
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          return Dialog(
            backgroundColor: AppColors.card(dialogContext),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            elevation: 0,
            child: Container(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'New Complaint',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.title(dialogContext),
                        ),
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.close,
                          color: AppColors.textSecondary(dialogContext),
                        ),
                        onPressed: () => Navigator.pop(dialogContext),
                      ),
                    ],
                  ),
                  Divider(color: AppColors.divider(dialogContext)),
                  const SizedBox(height: 8),
                  Text(
                    'Description',
                    style: TextStyle(
                      fontWeight: FontWeight.w500,
                      color: AppColors.textPrimary(dialogContext),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _complaintController,
                    maxLines: 5,
                    maxLength: 500,
                    style: TextStyle(
                      color: AppColors.textPrimary(dialogContext),
                    ),
                    decoration: InputDecoration(
                      hintText: 'Please provide detailed information...',
                      hintStyle: TextStyle(
                        color: AppColors.textSecondary(dialogContext),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(
                          color: (_showMinLengthError || _showMaxLengthError)
                              ? Colors.red
                              : AppColors.border(dialogContext),
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(
                          color: (_showMinLengthError || _showMaxLengthError)
                              ? Colors.red
                              : AppColors.border(dialogContext),
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: AppColors.primary),
                      ),
                      errorBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Colors.red),
                      ),
                      focusedErrorBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Colors.red),
                      ),
                      counterText: "",
                      fillColor: isDarkMode
                          ? Colors.grey.shade900
                          : Colors.white,
                      filled: true,
                    ),
                    onChanged: (value) {
                      setDialogState(() {
                        if (_showMinLengthError && value.length >= 20) {
                          _showMinLengthError = false;
                        }
                        if (_showMaxLengthError && value.length <= 500) {
                          _showMaxLengthError = false;
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (_complaintController.text.isNotEmpty &&
                          _complaintController.text.length < 20)
                        Text(
                          '⚠️ Minimum 20 characters required',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.orange,
                          ),
                        )
                      else if (_showMinLengthError)
                        Text(
                          '❌ Complaint must be at least 20 characters',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.red,
                          ),
                        )
                      else
                        const SizedBox(width: 1),
                      Text(
                        '${_complaintController.text.length}/500',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: _complaintController.text.length > 500
                              ? Colors.red
                              : (_complaintController.text.length < 20 &&
                                        _complaintController.text.isNotEmpty
                                    ? Colors.orange
                                    : AppColors.textSecondary(dialogContext)),
                        ),
                      ),
                    ],
                  ),
                  if (_showMaxLengthError)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '❌ Complaint must be at most 500 characters',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.red,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: AppColors.primary,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'All complaints are confidential',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary(dialogContext),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext),
                        child: Text(
                          'Cancel',
                          style: TextStyle(
                            color: AppColors.textSecondary(dialogContext),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: () async {
                          final complaintText = _complaintController.text
                              .trim();

                          setDialogState(() {
                            _showMinLengthError = false;
                            _showMaxLengthError = false;
                          });

                          // Validation checks
                          if (complaintText.isEmpty) {
                            setDialogState(() => _showMinLengthError = true);
                            return;
                          }

                          if (complaintText.length < 20) {
                            setDialogState(() => _showMinLengthError = true);
                            return;
                          }

                          if (complaintText.length > 500) {
                            setDialogState(() => _showMaxLengthError = true);
                            return;
                          }

                          // Get scholar provider
                          final scholarProvider = Provider.of<ScholarProvider>(
                            dialogContext,
                            listen: false,
                          );

                          // Get IDs from ScholarProvider
                          String? regId = scholarProvider.regId;
                          String? userId = scholarProvider.scholarId;

                          print("📝 reg_id from ScholarProvider: $regId");
                          print("📝 user_id from ScholarProvider: $userId");

                          // Fallback to storage if needed
                          if (regId == null || regId.isEmpty) {
                            regId = await _storage.read(key: 'reg_id');
                            print("📝 reg_id from storage: $regId");
                          }

                          if (userId == null || userId.isEmpty) {
                            userId = await _storage.read(key: 'user_id');
                            print("📝 user_id from storage: $userId");
                          }

                          // Validate we have required data
                          if (regId == null || regId.isEmpty) {
                            ScaffoldMessenger.of(dialogContext).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Registration ID not found. Please logout and login again.',
                                ),
                                backgroundColor: Colors.red,
                              ),
                            );
                            return;
                          }

                          if (userId == null || userId.isEmpty) {
                            ScaffoldMessenger.of(dialogContext).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'User ID not found. Please logout and login again.',
                                ),
                                backgroundColor: Colors.red,
                              ),
                            );
                            return;
                          }

                          // Close dialog
                          Navigator.pop(dialogContext);

                          // Submit complaint using the dedicated method
                          await _submitComplaint(complaintText);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: _isSubmitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Submit'),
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

  void _showReplyModalDialog(Map<String, dynamic> complaint) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    // Format dates
    String registeredDate = 'N/A';
    if (complaint['complt_reg_dt'] != null) {
      try {
        final date = DateTime.parse(complaint['complt_reg_dt']);
        registeredDate = DateFormat('dd MMM yyyy').format(date);
      } catch (e) {
        registeredDate = complaint['complt_reg_dt'].toString();
      }
    }

    String repliedDate = 'Not replied yet';
    if (complaint['reply_dt'] != null &&
        complaint['reply_dt'].toString().isNotEmpty) {
      try {
        final date = DateTime.parse(complaint['reply_dt'].toString());
        repliedDate = DateFormat('dd MMM yyyy').format(date);
      } catch (e) {
        repliedDate = complaint['reply_dt'].toString();
      }
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.card(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      isScrollControlled: true,
      builder: (context) => SingleChildScrollView(
        child: Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Text(
                  'Response from Support',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.title(context),
                  ),
                ),
              ),
              Divider(color: AppColors.divider(context)),
              const SizedBox(height: 8),
              // Your Complaint Section
              Text(
                'Your Complaint:',
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                  color: AppColors.textPrimary(context),
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDarkMode
                      ? Colors.grey.shade800
                      : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      complaint['complaint'] ?? '',
                      style: TextStyle(color: AppColors.textPrimary(context)),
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
                          'Registered: $registeredDate',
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
              const SizedBox(height: 12),
              // Reply Section
              Text(
                'Reply:',
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                  color: AppColors.textPrimary(context),
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDarkMode
                      ? Colors.green.shade900.withOpacity(0.3)
                      : Colors.green.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      complaint['reply_content'] ?? 'No response yet',
                      style: TextStyle(color: AppColors.textPrimary(context)),
                    ),
                    if (complaint['reply_content'] != null &&
                        complaint['reply_content'].toString().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Row(
                          children: [
                            Icon(
                              Icons.calendar_today,
                              size: 12,
                              color: AppColors.textSecondary(context),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Replied: $repliedDate',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text('Close'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showRatingModalDialog(Map<String, dynamic> complaint) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    // Get existing rating and convert to label
    final existingRating = complaint['ratings'] ?? 0;
    String existingRatingLabel = '';

    // Map rating number to label
    switch (existingRating) {
      case 5:
        existingRatingLabel = 'excellent';
        break;
      case 4:
        existingRatingLabel = 'great';
        break;
      case 3:
        existingRatingLabel = 'good';
        break;
      case 2:
        existingRatingLabel = 'average';
        break;
      case 1:
        existingRatingLabel = 'bad';
        break;
      default:
        existingRatingLabel = '';
    }

    String localRating = existingRatingLabel; // Preselect existing rating

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.card(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setStateDialog) {
          return Container(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  existingRating > 0
                      ? 'Update Your Rating'
                      : 'Rate Our Response',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.title(context),
                  ),
                ),
                Divider(color: AppColors.divider(context)),
                const SizedBox(height: 8),
                Text(
                  existingRating > 0
                      ? 'You rated this as ${existingRatingLabel.toUpperCase()}. Update your rating?'
                      : 'How would you rate this response?',
                  style: TextStyle(color: AppColors.textSecondary(context)),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _RatingChip(
                      label: 'Excellent',
                      icon: Icons.emoji_events,
                      color: Colors.amber,
                      isSelected: localRating == 'excellent',
                      onSelected: () =>
                          setStateDialog(() => localRating = 'excellent'),
                      isDarkMode: isDarkMode,
                    ),
                    _RatingChip(
                      label: 'Great',
                      icon: Icons.star,
                      color: Colors.blue,
                      isSelected: localRating == 'great',
                      onSelected: () =>
                          setStateDialog(() => localRating = 'great'),
                      isDarkMode: isDarkMode,
                    ),
                    _RatingChip(
                      label: 'Good',
                      icon: Icons.thumb_up,
                      color: Colors.green,
                      isSelected: localRating == 'good',
                      onSelected: () =>
                          setStateDialog(() => localRating = 'good'),
                      isDarkMode: isDarkMode,
                    ),
                    _RatingChip(
                      label: 'Average',
                      icon: Icons.sentiment_neutral,
                      color: Colors.grey,
                      isSelected: localRating == 'average',
                      onSelected: () =>
                          setStateDialog(() => localRating = 'average'),
                      isDarkMode: isDarkMode,
                    ),
                    _RatingChip(
                      label: 'Bad',
                      icon: Icons.thumb_down,
                      color: Colors.red,
                      isSelected: localRating == 'bad',
                      onSelected: () =>
                          setStateDialog(() => localRating = 'bad'),
                      isDarkMode: isDarkMode,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(
                        'Cancel',
                        style: TextStyle(
                          color: AppColors.textSecondary(context),
                        ),
                      ),
                    ),
                    if (localRating.isNotEmpty)
                      ElevatedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          setState(() {
                            _selectedComplaint = complaint;
                            _selectedRating = localRating;
                          });
                          _updateRating();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: Text(existingRating > 0 ? 'Update' : 'Submit'),
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showViewModalDialog(Map<String, dynamic> complaint) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.card(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Text(
                'Complaint Details',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.title(context),
                ),
              ),
            ),
            Divider(color: AppColors.divider(context)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDarkMode ? Colors.grey.shade800 : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                complaint['complaint'] ?? '',
                style: TextStyle(color: AppColors.textPrimary(context)),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Registered on: ${complaint['complt_reg_dt'] != null ? DateFormat('dd MMM yyyy').format(DateTime.parse(complaint['complt_reg_dt'])) : 'N/A'}',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary(context),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text('Close'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDeleteConfirmDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Delete Complaint'),
        content: const Text('Are you sure you want to delete this complaint?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _deleteComplaint();
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}

// Complaint Card Widget
class _ComplaintCard extends StatelessWidget {
  final int slNo;
  final String ticketId;
  final String complaint;
  final String date;
  final String status;
  final bool hasReply;
  final String? replyContent;
  final String? replyDate;
  final int? rating;
  final bool isDeletable;
  final VoidCallback onView;
  final VoidCallback onViewReply;
  final VoidCallback onRate;
  final VoidCallback onDelete;
  final bool isDarkMode;

  const _ComplaintCard({
    required this.slNo,
    required this.ticketId,
    required this.complaint,
    required this.date,
    required this.status,
    required this.hasReply,
    this.replyContent,
    this.replyDate,
    this.rating,
    required this.isDeletable,
    required this.onView,
    required this.onViewReply,
    required this.onRate,
    required this.onDelete,
    required this.isDarkMode,
  });

  Color _getStatusColor() {
    switch (status.toLowerCase()) {
      case 'resolved':
        return Colors.green;
      case 'in progress':
        return Colors.purple;
      default:
        return Colors.orange;
    }
  }

  Widget _getRatingBadge() {
    if (rating == null || rating == 0) return const SizedBox.shrink();

    Map<String, dynamic> ratingConfig;
    switch (rating) {
      case 5:
        ratingConfig = {
          'label': 'Excellent',
          'icon': Icons.emoji_events,
          'color': Colors.amber,
        };
        break;
      case 4:
        ratingConfig = {
          'label': 'Great',
          'icon': Icons.star,
          'color': Colors.blue,
        };
        break;
      case 3:
        ratingConfig = {
          'label': 'Good',
          'icon': Icons.thumb_up,
          'color': Colors.green,
        };
        break;
      case 2:
        ratingConfig = {
          'label': 'Average',
          'icon': Icons.sentiment_neutral,
          'color': Colors.grey,
        };
        break;
      default:
        ratingConfig = {
          'label': 'Bad',
          'icon': Icons.thumb_down,
          'color': Colors.red,
        };
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: ratingConfig['color'].withOpacity(isDarkMode ? 0.2 : 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ratingConfig['icon'], size: 14, color: ratingConfig['color']),
          const SizedBox(width: 4),
          Text(
            ratingConfig['label'],
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: ratingConfig['color'],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    String shortComplaint = complaint.length > 50
        ? '${complaint.substring(0, 47)}...'
        : complaint;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header Row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: AppColors.iconColors(
                              context,
                            ).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '$slNo',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppColors.iconColors(context),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ticketId,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: isDarkMode
                                    ? Colors.white
                                    : Colors.black87,
                              ),
                            ),
                            Text(
                              date,
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade500,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _getStatusColor().withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        status,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: _getStatusColor(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Complaint Text
                Text(
                  shortComplaint,
                  style: TextStyle(
                    fontSize: 14,
                    color: isDarkMode ? Colors.white70 : Colors.black87,
                  ),
                ),
                const SizedBox(height: 12),
                // Action Buttons
                Row(
                  children: [
                    _ActionButton(
                      icon: Icons.remove_red_eye,
                      label: 'Complaint',
                      onTap: onView,
                    ),
                    if (hasReply)
                      _ActionButton(
                        icon: Icons.message_rounded,
                        label: 'Reply',
                        onTap: onViewReply,
                      ),
                    if (status.toLowerCase() == 'resolved')
                      _ActionButton(
                        icon: Icons.star_rate,
                        label: rating != null && rating! > 0
                            ? 'Update'
                            : 'Rate',
                        onTap: onRate,
                      ),
                    if (isDeletable)
                      _ActionButton(
                        icon: Icons.delete_outline,
                        label: 'Delete',
                        onTap: onDelete,
                        isDestructive: true,
                      ),
                  ],
                ),
                // Rating Badge
                if (rating != null && rating! > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: _getRatingBadge(),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final int value;
  final IconData icon;
  final Color color;
  final bool isDarkMode;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    required this.isDarkMode,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 90, // Reduced from 100
      margin: const EdgeInsets.only(right: 10),
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(12), // Reduced from 16
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8),
        ],
      ),
      padding: const EdgeInsets.symmetric(
        vertical: 8,
        horizontal: 6,
      ), // Reduced padding
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(5), // Reduced from 8
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8), // Reduced from 10
            ),
            child: Icon(icon, color: color, size: 18), // Reduced from 24
          ),
          const SizedBox(height: 4), // Reduced from 8
          Text(
            value.toString(),
            style: const TextStyle(
              fontSize: 14, // Reduced from 18
              fontWeight: FontWeight.bold,
            ),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2), // Added small spacing
          Text(
            title,
            style: TextStyle(
              fontSize: 12, // Reduced from 11
              color: isDarkMode ? Colors.white70 : Colors.grey.shade600,
            ),
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onSelected;

  const _FilterChip({
    required this.label,
    required this.isSelected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: FilterChip(
        label: Text(
          label,
          style: TextStyle(
            fontSize: 12, // Reduced font size
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
        selected: isSelected,
        onSelected: (_) => onSelected(),
        backgroundColor: isDarkMode
            ? Colors.grey.shade800
            : Colors.grey.shade100,
        selectedColor: AppColors.secondary.withOpacity(0.2),
        checkmarkColor: AppColors.secondary,
        side: BorderSide(
          color: isSelected
              ? AppColors.secondary
              : (isDarkMode ? Colors.grey.shade700 : Colors.grey.shade300),
          width: 0.5,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 4,
        ), // Reduced padding
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        labelStyle: TextStyle(
          color: isSelected
              ? AppColors.secondary
              : (isDarkMode ? Colors.white70 : Colors.grey.shade700),
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isDestructive;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isDestructive = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: isDestructive ? Colors.red : AppColors.secondary,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: isDestructive ? Colors.red : AppColors.secondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RatingChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool isSelected;
  final VoidCallback onSelected;
  final bool isDarkMode;

  const _RatingChip({
    required this.label,
    required this.icon,
    required this.color,
    required this.isSelected,
    required this.onSelected,
    required this.isDarkMode,
  });

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: isSelected ? Colors.white : color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: isSelected ? Colors.white : color,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
      selected: isSelected,
      onSelected: (_) => onSelected(),
      backgroundColor: isDarkMode ? Colors.grey.shade800 : Colors.grey.shade100,
      selectedColor: color,
      checkmarkColor: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: isSelected
            ? BorderSide.none
            : BorderSide(color: color.withOpacity(0.5)),
      ),
    );
  }
}
