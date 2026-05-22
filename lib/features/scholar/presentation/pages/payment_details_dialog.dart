// lib/features/payment/presentation/pages/payment_details_dialog.dart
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
  
  // If it's a date field, format it
  if (isDate && value is String) {
    return _formatDate(value);
  }
  
  return value.toString();
}

String _formatDate(String dateTimeStr) {
  try {
    // Handle different date formats
    String dateStr = dateTimeStr;
    
    // If it contains space (like "2026-04-17 06:34:50"), take just the date part
    if (dateStr.contains(' ')) {
      dateStr = dateStr.split(' ')[0];
    }
    // If it contains T (ISO format), take just the date part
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

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    
    // Convert balance amount to number for comparison
    final balanceAmount = _getNumberValue(payment['bal_amt']);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: MediaQuery.of(context).size.width * 0.9,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.card(context),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "Payment Details ",
                  // "Payment Details #$serialNo",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.title(context),
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close, color: AppColors.iconColors(context)),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const Divider(),
            const SizedBox(height: 8),

            // Payment Details
       _buildDetailRow(context, "Payment Date", _getValue(payment['pay_dt_tm'], isDate: true)),
            const SizedBox(height: 12),
            _buildDetailRow(context, "Total Amount", "₹ ${_getValue(payment['total_amount'])}"),
            const SizedBox(height: 12),

            _buildDetailRow(
              context,
              "Amount Paid",
              "₹ ${_getValue(payment['pay_received'])}",
              isHighlighted: true,
            ),
            const SizedBox(height: 12),

            _buildDetailRow(context, "Total Paid", "₹ ${_getValue(payment['tot_paid'])}"),
    if (balanceAmount > 0)
  Column(
    children: [
      const SizedBox(height: 12),
      _buildDetailRow(
        context, 
        "Balance Amount", 
        "₹ ${_getValue(payment['bal_amt'])}",
        highlightValue: true, // Add this parameter
      ),
    ],
  ),
            // const SizedBox(height: 12),
            // _buildDetailRow(context, "Payment Mode", "Bank Transfer"),
            const SizedBox(height: 12),
            _buildDetailRow(context, "Bank Name", _getValue(payment['bank']?['bank_nm'])),
            const SizedBox(height: 12),
            // _buildDetailRow(context, "Status", _getValue(payment['pay_status'])),
            // const SizedBox(height: 12),
            _buildDetailRow(context, "Payment Purpose", _getValue(payment['purpose']?['pay_purpose'])),
            const SizedBox(height: 12),
            const SizedBox(height: 12),
            
       
            
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.gradientStart,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text("Close"),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(
  BuildContext context, 
  String label, 
  String value, {
  bool isHighlighted = false,
  bool highlightValue = false,  // New parameter for red highlighting
}) {
  // Determine if we should use red color for the value
  bool shouldHighlightRed = highlightValue;
  
  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 110,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: AppColors.textSecondary(context),
          ),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: isHighlighted || highlightValue ? FontWeight.bold : FontWeight.normal,
            color: highlightValue
                ? Colors.red  // Red color for balance amount
                : (isHighlighted
                    ? AppColors.success
                    : AppColors.title(context)),
          ),
        ),
      ),
    ],
  );
}
}