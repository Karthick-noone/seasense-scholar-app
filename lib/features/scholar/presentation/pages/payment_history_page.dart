import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../../../../core/theme/app_colors.dart';
import '../../../../../providers/payment_provider.dart';
import '../../../../../providers/scholar_provider.dart';
import 'package:seasense_scholar_app/features/scholar/presentation/pages/payment_details_dialog.dart';

class PaymentHistoryPage extends StatefulWidget {
  const PaymentHistoryPage({super.key});

  @override
  State<PaymentHistoryPage> createState() => _PaymentHistoryPageState();
}

class _PaymentHistoryPageState extends State<PaymentHistoryPage> {
  int _currentPage = 1;
  int _rowsPerPage = 10;
  Map<String, dynamic>? _selectedPayment;
  Map<String, dynamic>? _downloadReceipt;

  @override
  void initState() {
    super.initState();
    _loadPayments();
  }

  Future<void> _loadPayments() async {
    final paymentProvider = Provider.of<PaymentProvider>(
      context,
      listen: false,
    );
    await paymentProvider.fetchPayments();
  }

  String _capsLetter(String? text) {
    if (text == null || text.isEmpty) return '';
    return text[0].toUpperCase() + text.substring(1);
  }

  String _numberToWords(int num) {
    const ones = [
      '',
      'One',
      'Two',
      'Three',
      'Four',
      'Five',
      'Six',
      'Seven',
      'Eight',
      'Nine',
    ];
    const tens = [
      '',
      '',
      'Twenty',
      'Thirty',
      'Forty',
      'Fifty',
      'Sixty',
      'Seventy',
      'Eighty',
      'Ninety',
    ];
    const teens = [
      'Ten',
      'Eleven',
      'Twelve',
      'Thirteen',
      'Fourteen',
      'Fifteen',
      'Sixteen',
      'Seventeen',
      'Eighteen',
      'Nineteen',
    ];

    String convertToWords(int n) {
      if (n == 0) return '';
      if (n < 10) return ones[n];
      if (n < 20) return teens[n - 10];
      if (n < 100) {
        return tens[n ~/ 10] + (n % 10 != 0 ? ' ${ones[n % 10]}' : '');
      }
      if (n < 1000) {
        return '${ones[n ~/ 100]} Hundred${n % 100 != 0 ? ' ${convertToWords(n % 100)}' : ''}';
      }
      if (n < 100000) {
        return '${convertToWords(n ~/ 1000)} Thousand${n % 1000 != 0 ? ' ${convertToWords(n % 1000)}' : ''}';
      }
      if (n < 10000000) {
        return '${convertToWords(n ~/ 100000)} Lakh${n % 100000 != 0 ? ' ${convertToWords(n % 100000)}' : ''}';
      }
      return '${convertToWords(n ~/ 10000000)} Crore${n % 10000000 != 0 ? ' ${convertToWords(n % 10000000)}' : ''}';
    }

    if (num == 0) return 'Zero';
    return convertToWords(num);
  }

  void _showPaymentDetailsDialog(Map<String, dynamic> payment, int serialNo) {
    showDialog(
      context: context,
      builder: (context) =>
          PaymentDetailsDialog(payment: payment, serialNo: serialNo),
    );
  }

  Future<void> _downloadReceiptAsPDF(Map<String, dynamic> payment) async {
    final scholarProvider = Provider.of<ScholarProvider>(
      context,
      listen: false,
    );
    final paymentProvider = Provider.of<PaymentProvider>(
      context,
      listen: false,
    );

    final pdf = pw.Document();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(20),
        build: (context) => [
          // Header with Logo
          pw.Center(
            child: pw.Column(
              children: [
                if (paymentProvider.companyLogo.isNotEmpty)
                  pw.Image(
                    pw.MemoryImage(
                      File(paymentProvider.companyLogo).readAsBytesSync(),
                    ),
                    width: 100,
                    height: 100,
                  ),
                pw.SizedBox(height: 10),
                pw.Text(
                  paymentProvider.companyName,
                  style: pw.TextStyle(
                    fontSize: 20,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  paymentProvider.companyAddress,
                  style: const pw.TextStyle(fontSize: 10),
                ),
                pw.Text(
                  'Email: ${paymentProvider.companyEmail} | Contact: ${paymentProvider.companyContact}',
                  style: const pw.TextStyle(fontSize: 9),
                ),
                pw.SizedBox(height: 20),
              ],
            ),
          ),

          // Receipt Title
          pw.Center(
            child: pw.Text(
              'PAYMENT RECEIPT',
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 10),

          // Date and Status Row
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Date: ${_formatDate(payment['pay_dt_tm'])}',
                style: const pw.TextStyle(fontSize: 11),
              ),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: pw.BoxDecoration(
                  color: payment['pay_status'] == 'approved'
                      ? PdfColors.green
                      : PdfColors.orange,
                  borderRadius: pw.BorderRadius.circular(20),
                ),
                child: pw.Text(
                  _capsLetter(payment['pay_status']),
                  style: const pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          pw.Divider(),
          pw.SizedBox(height: 10),

          // Scholar Details Section
          pw.Text(
            'SCHOLAR DETAILS',
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 10),
          _buildInfoRow('Scholar Name:', scholarProvider.name),
          _buildInfoRow('Scholar ID:', scholarProvider.scholarId),
          _buildInfoRow('Email:', scholarProvider.email),
          _buildInfoRow('Contact:', scholarProvider.mobile),
          _buildInfoRow(
            'Work Description:',
            scholarProvider.workDesc,
            isMultiLine: true,
          ),
          pw.SizedBox(height: 15),

          // Payment Details Section
          pw.Text(
            'PAYMENT DETAILS',
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 10),
          _buildInfoRow('Payment Purpose:', payment['purpose']['pay_purpose']),
          _buildInfoRow('Total Amount:', '₹${payment['total_amount']}'),
          _buildInfoRow(
            'Last Payment Amount:',
            '₹${payment['pay_received']}',
            isHighlighted: true,
          ),
          _buildInfoRow('Total Paid:', '₹${payment['tot_paid']}'),
          if (payment['bal_amt'] > 0)
            _buildInfoRow('Balance Amount:', '₹${payment['bal_amt']}'),
          _buildInfoRow(
            'Last Payment Amount in Words:',
            '${_numberToWords(payment['pay_received'])} Rupees Only',
          ),
          pw.SizedBox(height: 15),

          // Referral Details Section (if referral amount exists)
          if (payment['referral_amount'] != null && payment['referral_amount'] > 0)
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'REFERRAL DETAILS',
                  style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
                ),
                pw.SizedBox(height: 10),
                if (payment['referrer_name'] != null)
                  _buildInfoRow('Referred By:', payment['referrer_name']),
                if (payment['referrer_id'] != null)
                  _buildInfoRow('Referrer ID:', payment['referrer_id']),
                _buildInfoRow('Referral Amount:', '₹${payment['referral_amount']}'),
                if (payment['referral_status'] != null)
                  _buildInfoRow('Referral Status:', _capsLetter(payment['referral_status'])),
                pw.SizedBox(height: 15),
              ],
            ),

          // Bank Details Section
          pw.Text(
            'BANK DETAILS',
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 10),
          _buildInfoRow(
            'Payment Method:',
            'Bank Transfer - ${payment['bank']['bank_nm']}',
          ),
          _buildInfoRow(
            'Account Status:',
            scholarProvider.gstStatus == 'gst' ? 'Account 1' : 'Account 2',
            // scholarProvider.account_type == 'gst' ? 'Account 1' : 'Account 2',
          ),
          pw.SizedBox(height: 20),

          // Footer
          pw.Divider(),
          pw.SizedBox(height: 10),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('Authorized Signature'),
                  pw.SizedBox(height: 30),
                  pw.Text(paymentProvider.companyName),
                ],
              ),
              pw.Text(
                'Generated on: ${DateTime.now().toString().split(' ')[0]}',
                style: const pw.TextStyle(fontSize: 9),
              ),
            ],
          ),
        ],
      ),
    );

    // Save the PDF
    await Printing.sharePdf(
      bytes: await pdf.save(),
      filename: 'receipt_${payment['id']}.pdf',
    );
  }

  pw.Widget _buildInfoRow(
    String label,
    String value, {
    bool isHighlighted = false,
    bool isMultiLine = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 4),
      child: pw.Row(
        crossAxisAlignment: isMultiLine
            ? pw.CrossAxisAlignment.start
            : pw.CrossAxisAlignment.center,
        children: [
          pw.SizedBox(
            width: 120,
            child: pw.Text(
              label,
              style: const pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: isHighlighted
                    ? pw.FontWeight.bold
                    : pw.FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(String? dateTime) {
    if (dateTime == null) return '';
    final date = DateTime.parse(dateTime);
    return '${date.day.toString().padLeft(2, '0')} ${_getMonthAbbr(date.month)} ${date.year}';
  }

  String _getMonthAbbr(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return months[month - 1];
  }

  List<int> _getPageNumbers(int totalPages, int currentPage) {
    List<int> pageNumbers = [];
    const int maxPagesToShow = 5;

    if (totalPages <= maxPagesToShow) {
      for (int i = 1; i <= totalPages; i++) {
        pageNumbers.add(i);
      }
    } else {
      int startPage = (currentPage - 2).clamp(1, totalPages);
      int endPage = (startPage + maxPagesToShow - 1).clamp(1, totalPages);

      if (endPage - startPage + 1 < maxPagesToShow) {
        startPage = (endPage - maxPagesToShow + 1).clamp(1, totalPages);
      }

      for (int i = startPage; i <= endPage; i++) {
        pageNumbers.add(i);
      }
    }
    return pageNumbers;
  }

  // Helper function to safely convert any value to double
  double _safeToDouble(dynamic value) {
    if (value == null) return 0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) {
      return double.tryParse(value) ?? 0;
    }
    return 0;
  }

  // Calculate total referral amount from overall_referral_amount field
  double _getTotalReferralAmount(List<Map<String, dynamic>> payments) {
    if (payments.isEmpty) return 0;
    // Check if first payment has overall_referral_amount
    final firstPayment = payments.first;
    if (firstPayment['overall_referral_amount'] != null) {
      return _safeToDouble(firstPayment['overall_referral_amount']);
    }
    // Fallback: sum all referral amounts
    double total = 0;
    for (var payment in payments) {
      if (payment['referral_amt'] != null) {
        total += _safeToDouble(payment['referral_amt']);
      }
    }
    return total;
  }

// Calculate total referrals by counting unique referral persons from referral_data
int _getTotalReferrals(List<Map<String, dynamic>> payments) {
  Set<String> uniqueReferralPersons = {};
  
  for (var payment in payments) {
    // Check if payment has referral_data
    if (payment['referral_data'] != null && payment['referral_data'] is List) {
      final referralData = payment['referral_data'] as List;
      for (var referral in referralData) {
        // Get the referred person name or ID to count unique referrals
        final person = referral['referred_person'] ?? 
                       referral['scholar_name'] ?? 
                       referral['id']?.toString();
        if (person != null) {
          uniqueReferralPersons.add(person.toString());
        }
      }
    }
  }
  
  return uniqueReferralPersons.length;
}

  // Get referral amount for a specific payment
  double _getPaymentReferralAmount(Map<String, dynamic> payment) {
    // Check for referral_amt field
    if (payment['referral_amt'] != null) {
      return _safeToDouble(payment['referral_amt']);
    }
    // Check for referral_amount field
    if (payment['referral_amount'] != null) {
      return _safeToDouble(payment['referral_amount']);
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: AppColors.background(context),
      appBar: AppBar(
        title: const Text(
          "Payment History",
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: AppColors.primary,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
        leading: IconButton(
          icon: const Icon(Icons.chevron_left),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Consumer2<PaymentProvider, ScholarProvider>(
        builder: (context, paymentProvider, scholarProvider, child) {
          if (paymentProvider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (paymentProvider.error != null) {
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
                    'Error loading payments',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: AppColors.title(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    paymentProvider.error!,
                    style: TextStyle(color: AppColors.textSecondary(context)),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () => paymentProvider.fetchPayments(),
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

          final payments = paymentProvider.payments;
          final firstPayment = payments.isNotEmpty ? payments.first : null;
          final approvedPayments = payments
              .where((p) => p['pay_status'] == 'approved')
              .toList();

          // Calculate totals
          final totalAmount = _safeToDouble(firstPayment?['total_amount']);
          final totalPaid = _safeToDouble(firstPayment?['tot_paid']);
          final balanceAmount = _safeToDouble(firstPayment?['bal_amt']);
          final totalTransactions = approvedPayments.length;
          
          // Calculate referral totals
          final totalReferralAmount = _getTotalReferralAmount(payments);
          final totalReferrals = _getTotalReferrals(payments);

          // Pagination
          final indexOfLastRow = _currentPage * _rowsPerPage;
          final indexOfFirstRow = indexOfLastRow - _rowsPerPage;
          final currentRows = payments.sublist(
            indexOfFirstRow < payments.length ? indexOfFirstRow : 0,
            indexOfLastRow < payments.length ? indexOfLastRow : payments.length,
          );
          final totalPages = (payments.length / _rowsPerPage).ceil();

          return RefreshIndicator(
            onRefresh: () => paymentProvider.fetchPayments(),
            color: AppColors.gradientStart,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Stats Cards Row - Payment Stats
                  Row(
                    children: [
                      Expanded(
                        child: _buildStatCard(
                          context,
                          title: 'Total Amount',
                          amount: totalAmount,
                          icon: Icons.currency_rupee,
                          color: Colors.green,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildStatCard(
                          context,
                          title: 'Total Paid',
                          amount: totalPaid,
                          icon: Icons.check_circle,
                          color: Colors.purple,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildStatCard(
                          context,
                          title: 'Pending Payment',
                          amount: balanceAmount,
                          icon: Icons.warning_amber,
                          color: Colors.orange,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildStatCard(
                          context,
                          title: 'Transactions',
                          amount: totalTransactions,
                          icon: Icons.receipt,
                          color: Colors.blue,
                          isCurrency: false,
                        ),
                      ),
                    ],
                  ),
                  
                  // Referral Stats Cards (show if any referral exists)
                  if (totalReferralAmount > 0 || totalReferrals > 0) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Colors.amber.withOpacity(0.1),
                            Colors.orange.withOpacity(0.05),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.amber.withOpacity(0.3),
                          width: 1.5,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.emoji_events,
                                  color: Colors.amber.shade700,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Referral Details',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.title(context),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildStatCard(
                                    context,
                                    title: 'Referral Amount',
                                    amount: totalReferralAmount,
                                    icon: Icons.card_giftcard,
                                    color: Colors.amber,
                                    isSmall: true,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _buildStatCard(
                                    context,
                                    title: 'Total Referrals',
                                    amount: totalReferrals,
                                    icon: Icons.people,
                                    color: Colors.teal,
                                    isCurrency: false,
                                    isSmall: true,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  
                  const SizedBox(height: 10),
// Top Controls (Rows per page and Print All) with Pagination Info
Container(
  padding: const EdgeInsets.symmetric(
    vertical: 8,
    horizontal: 12,
  ),
  decoration: BoxDecoration(
    color: AppColors.card(context),
    borderRadius: BorderRadius.circular(8),
  ),
  child: Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      // Pagination Info - Left side
      Text(
        'Showing ${indexOfFirstRow + 1} to ${indexOfLastRow < payments.length ? indexOfLastRow : payments.length} of ${payments.length} entries',
        style: TextStyle(
          color: AppColors.textSecondary(context),
          fontSize: 12,
        ),
      ),
      // Rows per page - Right side
      Row(
        children: [
          Text(
            'Rows per page:',
            style: TextStyle(
              color: AppColors.textSecondary(context),
              fontSize: 12,
            ),
          ),
          const SizedBox(width: 6),
       Container(
  padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 0), // Reduced padding
  decoration: BoxDecoration(
    border: Border.all(
      color: AppColors.border(context),
    ),
    borderRadius: BorderRadius.circular(4),
  ),
  child: DropdownButton<int>(
    value: _rowsPerPage,
    underline: const SizedBox(),
    dropdownColor: AppColors.card(context),
    style: TextStyle(
      color: AppColors.title(context),
      fontSize: 11, // Smaller font
    ),
    isDense: true, // Makes dropdown more compact
    items: [5, 10, 25, 50, 100].map((value) {
      return DropdownMenuItem<int>(
        value: value,
        child: Text(
          value.toString(),
          style: TextStyle(fontSize: 11),
        ),
      );
    }).toList(),
    onChanged: (value) {
      setState(() {
        _rowsPerPage = value!;
        _currentPage = 1;
      });
    },
  ),
),
        ],
      ),
    ],
  ),
),
                  const SizedBox(height: 10),

                  // Payments Table
                  Container(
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
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        columnSpacing: 20,
                        headingRowColor: WidgetStateProperty.all(
                          isDarkMode
                              ? Colors.grey.shade800
                              : const Color(0xFFE8EAF6),
                        ),
                        columns: const [
                          DataColumn(label: Text('Date')),
                          DataColumn(label: Text('Payment Purpose')),
                          DataColumn(label: Text('Paid Amount')),
                          // DataColumn(label: Text('Bank')),
                          DataColumn(label: Text('Status')),
                          DataColumn(label: Text('View')),
                          // DataColumn(label: Text('Receipt')),
                        ],
                        rows: currentRows.map((payment) {
                          final referralAmount = _getPaymentReferralAmount(payment);
                          final hasReferral = referralAmount > 0;
                          
                          return DataRow(
                            cells: [
                              DataCell(
                                Text(
                                  _formatDate(payment['pay_dt_tm']),
                                  style: TextStyle(
                                    color: isDarkMode
                                        ? Colors.white70
                                        : Colors.black87,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              DataCell(
                                Container(
                                  constraints: const BoxConstraints(
                                    maxWidth: 150,
                                  ),
                                  child: Text(
                                    payment['purpose']['pay_purpose'],
                                    style: TextStyle(
                                      color: isDarkMode
                                          ? Colors.white70
                                          : Colors.black87,
                                      fontSize: 13,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                              DataCell(
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '₹${_safeToDouble(payment['pay_received']).toStringAsFixed(2)}',
                                      style: TextStyle(
                                        color: Colors.green.shade700,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                    ),
                                    if (hasReferral)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.amber.shade100,
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.emoji_events,
                                              size: 10,
                                              color: Colors.amber.shade800,
                                            ),
                                            const SizedBox(width: 2),
                                            Text(
                                              '₹${referralAmount.toStringAsFixed(2)}',
                                              style: TextStyle(
                                                color: Colors.amber.shade800,
                                                fontSize: 10,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              // DataCell(
                              //   Text(
                              //     payment['bank']['bank_nm'],
                              //     style: TextStyle(
                              //       color: isDarkMode
                              //           ? Colors.white70
                              //           : Colors.black87,
                              //       fontSize: 13,
                              //     ),
                              //   ),
                              // ),
                              DataCell(
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: payment['pay_status'] == 'approved'
                                        ? Colors.green.withOpacity(0.2)
                                        : Colors.orange.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    _capsLetter(payment['pay_status']),
                                    style: TextStyle(
                                      color: payment['pay_status'] == 'approved'
                                          ? Colors.green
                                          : Colors.orange,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ),
                              DataCell(
                                IconButton(
                                  iconSize: 18,
                                  icon: const Icon(Icons.remove_red_eye),
                                  color: AppColors.primary,
                                  onPressed: () {
                                    final serialNumber =
                                        indexOfFirstRow +
                                        currentRows.indexOf(payment) +
                                        1;
                                    _showPaymentDetailsDialog(
                                      payment,
                                      serialNumber,
                                    );
                                  },
                                ),
                              ),
                               // DataCell(
                              //   IconButton(
                              //     icon: const Icon(Icons.download),
                              //     color: AppColors.primary,
                              //     onPressed: () {
                              //       setState(() {
                              //         _downloadReceipt = payment;
                              //       });
                              //     },
                              //   ),
                              // ),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
                  ),

                  // Pagination Controls
                  if (payments.isNotEmpty && totalPages > 1)
                    Container(
                      margin: const EdgeInsets.only(top: 20),
                      padding: const EdgeInsets.symmetric(
                        vertical: 12,
                        horizontal: 16,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.card(context),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              IconButton(
                                icon: const Icon(Icons.first_page, size: 20),
                                onPressed: _currentPage != 1
                                    ? () => setState(() => _currentPage = 1)
                                    : null,
                              ),
                              IconButton(
                                icon: const Icon(Icons.chevron_left, size: 20),
                                onPressed: _currentPage != 1
                                    ? () => setState(() => _currentPage--)
                                    : null,
                              ),
                              ..._getPageNumbers(totalPages, _currentPage).map((
                                page,
                              ) {
                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  child: Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: _currentPage == page
                                          ? AppColors.gradientStart
                                          : Colors.transparent,
                                      shape: BoxShape.circle,
                                    ),
                                    child: InkWell(
                                      onTap: () =>
                                          setState(() => _currentPage = page),
                                      child: Center(
                                        child: Text(
                                          page.toString(),
                                          style: TextStyle(
                                            color: _currentPage == page
                                                ? Colors.white
                                                : AppColors.title(context),
                                            fontWeight: _currentPage == page
                                                ? FontWeight.bold
                                                : FontWeight.normal,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }),
                              IconButton(
                                icon: const Icon(Icons.chevron_right, size: 20),
                                onPressed: _currentPage != totalPages
                                    ? () => setState(() => _currentPage++)
                                    : null,
                              ),
                              IconButton(
                                icon: const Icon(Icons.last_page, size: 20),
                                onPressed: _currentPage != totalPages
                                    ? () => setState(
                                        () => _currentPage = totalPages,
                                      )
                                    : null,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildStatCard(
    BuildContext context, {
    required String title,
    required dynamic amount,
    required IconData icon,
    required Color color,
    bool isCurrency = true,
    bool isSmall = false,
  }) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    
    // Format the amount properly
    String displayAmount;
    if (isCurrency) {
      if (amount is double || amount is int) {
        displayAmount = '₹${amount.toString()}';
      } else {
        displayAmount = '₹${amount.toString()}';
      }
    } else {
      displayAmount = amount.toString();
    }

    return Container(
      padding: EdgeInsets.all(isSmall ? 12 : 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withOpacity(isDarkMode ? 0.2 : 0.1),
            color.withOpacity(isDarkMode ? 0.1 : 0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.3), width: 1),
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(isSmall ? 8 : 10),
            decoration: BoxDecoration(
              color: color.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: isSmall ? 20 : 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: isSmall ? 11 : 12,
                    color: AppColors.textSecondary(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  displayAmount,
                  style: TextStyle(
                    fontSize: isSmall ? 14 : 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.title(context),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}