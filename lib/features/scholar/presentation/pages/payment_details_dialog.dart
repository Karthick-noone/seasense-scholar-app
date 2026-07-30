import 'package:flutter/material.dart';
import 'package:seasense_scholar_app/core/theme/app_colors.dart';

class PaymentDetailsDialog extends StatelessWidget {
  final Map<String, dynamic> payment;
  final int serialNo;

  const PaymentDetailsDialog({
    super.key,
    required this.payment,
    required this.serialNo,
  });

  double _getNumberValue(dynamic value) {
    if (value == null) return 0;
    if (value is String) {
      return double.tryParse(value) ?? 0;
    }
    if (value is int) return value.toDouble();
    if (value is double) return value;
    return 0;
  }

  String _getValue(dynamic value, {bool isDate = false}) {
    if (value == null) return 'N/A';
    if (value is String && value.isEmpty) return 'N/A';
    
    if (isDate && value is String) {
      return _formatDate(value);
    }
    
    return value.toString();
  }

  String _formatDate(String dateTimeStr) {
    try {
      String dateStr = dateTimeStr;
      
      if (dateStr.contains(' ')) {
        dateStr = dateStr.split(' ')[0];
      }
      if (dateStr.contains('T')) {
        dateStr = dateStr.split('T')[0];
      }
      
      final date = DateTime.parse(dateStr);
      return '${date.day.toString().padLeft(2, '0')} ${_getMonthAbbr(date.month)} ${date.year}';
    } catch (e) {
      return dateTimeStr;
    }
  }

  String _getMonthAbbr(int month) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return months[month - 1];
  }

  Color _getStatusColor(String? status) {
    if (status == null) return Colors.grey;
    final lowerStatus = status.toLowerCase();
    if (lowerStatus == 'approved') return Colors.green;
    if (lowerStatus == 'pending') return Colors.orange;
    if (lowerStatus == 'rejected') return Colors.red;
    return Colors.grey;
  }

  Color _getStatusBgColor(String? status) {
    if (status == null) return Colors.grey.withOpacity(0.1);
    final lowerStatus = status.toLowerCase();
    if (lowerStatus == 'approved') return Colors.green.withOpacity(0.15);
    if (lowerStatus == 'pending') return Colors.orange.withOpacity(0.15);
    if (lowerStatus == 'rejected') return Colors.red.withOpacity(0.15);
    return Colors.grey.withOpacity(0.1);
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    
    final balanceAmount = _getNumberValue(payment['bal_amt']);
    final referralAmount = _getNumberValue(payment['referral_amt']);
    final totalReferralAmt = _getNumberValue(payment['total_referral_amt']);
    final referralData = payment['referral_data'] as List? ?? [];
    final hasReferral = referralAmount > 0 || referralData.isNotEmpty;
    
// Get account type - display Account 1 for GST, Account 2 for non-GST
final accountType = payment['bank']?['account_type'] ?? '';
final displayAccountType = accountType.toLowerCase() == 'gst' ? 'Account 1' : 'Account 2';
    // Prepare payment details map
    final paymentDetails = {
      'Total Amount': '₹ ${_getValue(payment['total_amount'])}',
      'Amount Paid': '₹ ${_getValue(payment['pay_received'])}',
      'Total Paid': '₹ ${_getValue(payment['tot_paid'])}',
      if (balanceAmount > 0) 'Balance Amount': '₹ ${_getValue(payment['bal_amt'])}',
      // 'Bank Name': _getValue(payment['bank']?['bank_nm']),
      // 'Account Type': displayAccountType,
      'Payment Purpose': _getValue(payment['purpose']?['pay_purpose']),
      'Status': _getValue(payment['pay_status']),
    };

    // Format payment date for header
    final paymentDate = _formatDate(payment['pay_dt_tm']);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: MediaQuery.of(context).size.width * 0.92,
        constraints: const BoxConstraints(
          maxHeight: 580,
          minHeight: 200,
        ),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.card(context),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header - Removed Transaction #, Added Date
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [AppColors.gradientStart, AppColors.gradientEnd],
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.receipt_long,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Payment Details",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.title(context),
                          ),
                        ),
                        Row(
                          children: [
                            Icon(
                              Icons.calendar_today,
                              size: 11,
                              color: AppColors.textSecondary(context),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              paymentDate,
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary(context),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
                IconButton(
                  icon: Icon(Icons.close, color: AppColors.iconColors(context), size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const Divider(height: 16),
            
            // Content - Flexible to take available space
            Flexible(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Payment Details Grid
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 8,
                        mainAxisSpacing: 6,
                        childAspectRatio: 3.0,
                      ),
                      itemCount: paymentDetails.length,
                      itemBuilder: (context, index) {
                        final key = paymentDetails.keys.elementAt(index);
                        final value = paymentDetails.values.elementAt(index);
                        
                        final isStatus = key == 'Status';
                        final isBalance = key == 'Balance Amount';
                        final isAmountPaid = key == 'Amount Paid';
                        
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isDarkMode 
                                ? Colors.grey.shade800.withOpacity(0.5)
                                : Colors.grey.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isDarkMode 
                                  ? Colors.grey.shade700 
                                  : Colors.grey.shade200,
                              width: 0.5,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                key,
                                style: TextStyle(
                                  fontSize: 9,
                                  color: AppColors.textSecondary(context),
                                  fontWeight: FontWeight.w500,
                                  letterSpacing: 0.2,
                                ),
                              ),
                              const SizedBox(height: 1),
                              if (isStatus)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _getStatusBgColor(payment['pay_status']),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    value,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: _getStatusColor(payment['pay_status']),
                                    ),
                                  ),
                                )
                              else
                                Text(
                                  value,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: isBalance 
                                        ? FontWeight.bold 
                                        : isAmountPaid 
                                            ? FontWeight.w600 
                                            : FontWeight.normal,
                                    color: isBalance 
                                        ? Colors.red 
                                        : isAmountPaid 
                                            ? AppColors.success 
                                            : AppColors.title(context),
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                        );
                      },
                    ),

                    // Referral Section
                    if (hasReferral) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Colors.amber.withOpacity(0.12),
                              Colors.orange.withOpacity(0.06),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: Colors.amber.withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Referral Header
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: Colors.amber.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Icon(
                                    Icons.emoji_events,
                                    color: Colors.amber.shade700,
                                    size: 14,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Referral Details',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.title(context),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            
                            // Referral Summary Cards
                            Row(
                              children: [
                                Expanded(
                                  child: _buildSummaryCard(
                                    context,
                                    'Referral Amount',
                                    '₹${totalReferralAmt.toStringAsFixed(2)}',
                                    Colors.amber.shade700,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _buildSummaryCard(
                                    context,
                                    'Total Referrals',
                                    referralData.length.toString(),
                                    Colors.teal,
                                  ),
                                ),
                              ],
                            ),
                            
                            if (referralData.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              const Divider(height: 12),
                              const SizedBox(height: 4),
                              
                              Row(
                                children: [
                                  Icon(
                                    Icons.people,
                                    size: 12,
                                    color: AppColors.textSecondary(context),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Referral List',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.title(context),
                                    ),
                                  ),
                                  const Spacer(),
//                                 Container(
//   padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
//   decoration: BoxDecoration(
//     color: Theme.of(context).brightness == Brightness.dark
//         ? Colors.white.withOpacity(0.08)
//         : Colors.black.withOpacity(0.06),
//     borderRadius: BorderRadius.circular(8),
//     border: Border.all(
//       color: Theme.of(context).dividerColor,
//     ),
//   ),
//   child: Text(
//     '${referralData.length}',
//     style: TextStyle(
//       fontSize: 10,
//       fontWeight: FontWeight.w600,
//       color: Theme.of(context).textTheme.bodyMedium!.color,
//     ),
//   ),
// )
                                ],
                              ),
                              const SizedBox(height: 4),
                              
                              // Referral Items with Date and Reason
                              ...referralData.map((referral) {
                                final referralDate = referral['referral_date'] ?? referral['created_at'];
                                final referralReason = referral['referral_reason'];
                                final hasReason = referralReason != null && referralReason.toString().isNotEmpty;
                                
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 4),
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: isDarkMode 
                                        ? Colors.grey.shade800 
                                        : Colors.white,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: Colors.grey.shade300,
                                      width: 0.5,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      // Row 1: Person Name and Status
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              referral['referred_person'] ?? 'N/A',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.title(context),
                                                fontSize: 12,
                                              ),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 1,
                                            ),
                                            decoration: BoxDecoration(
                                              color: _getStatusBgColor(referral['referral_status']),
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              _getValue(referral['referral_status']),
                                              style: TextStyle(
                                                fontSize: 9,
                                                fontWeight: FontWeight.w500,
                                                color: _getStatusColor(referral['referral_status']),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      
                                      // Row 2: Amount and Date
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            'Amount: ₹${_getValue(referral['referral_amount'])}',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w500,
                                              color: AppColors.success,
                                            ),
                                          ),
                                          if (referralDate != null) ...[
                                            Row(
                                              children: [
                                                Icon(
                                                  Icons.calendar_today,
                                                  size: 10,
                                                  color: AppColors.textSecondary(context),
                                                ),
                                                const SizedBox(width: 2),
                                                Text(
                                                  _formatDate(referralDate.toString()),
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    color: AppColors.textSecondary(context),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ],
                                      ),
                                      
                                      // Row 3: Reason (if exists)
                                      if (hasReason) ...[
                                        const SizedBox(height: 2),
                                        Row(
                                          children: [
                                            Icon(
                                              Icons.note,
                                              size: 10,
                                              color: AppColors.textSecondary(context),
                                            ),
                                            const SizedBox(width: 2),
                                            Expanded(
                                              child: Text(
                                                referralReason.toString(),
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  color: AppColors.textSecondary(context),
                                                  fontStyle: FontStyle.italic,
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                                maxLines: 2,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                );
                              }).toList(),
                            ],
                          ],
                        ),
                      ),
                    ],
                    
                    const SizedBox(height: 4),
                  ],
                ),
              ),
            ),

            // Close Button
            // const SizedBox(height: 10),
            // SizedBox(
            //   width: double.infinity,
            //   child: ElevatedButton(
            //     onPressed: () => Navigator.pop(context),
            //     style: ElevatedButton.styleFrom(
            //       backgroundColor: AppColors.gradientStart,
            //       foregroundColor: Colors.white,
            //       padding: const EdgeInsets.symmetric(vertical: 10),
            //       shape: RoundedRectangleBorder(
            //         borderRadius: BorderRadius.circular(10),
            //       ),
            //       elevation: 0,
            //       minimumSize: const Size(double.infinity, 40),
            //     ),
            //     child: const Text(
            //       "Close",
            //       style: TextStyle(
            //         fontSize: 13,
            //         fontWeight: FontWeight.w600,
            //       ),
            //     ),
            //   ),
            // ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCard(
    BuildContext context,
    String title,
    String value,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.2), width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 8,
              color: AppColors.textSecondary(context),
              fontWeight: FontWeight.w500,
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}