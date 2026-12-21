import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';

class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key});

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  String _role = 'customer';
  bool _isLoadingRole = true;

  @override
  void initState() {
    super.initState();
    _loadUserRole();
  }

  Future<void> _loadUserRole() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) {
        setState(() {
          _role = 'customer';
          _isLoadingRole = false;
        });
      }
      return;
    }

    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final data = doc.data();
      final loadedRole = (data?['role'] ?? 'customer').toString().toLowerCase();

      if (mounted) {
        setState(() {
          _role = loadedRole;
          _isLoadingRole = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _role = 'customer';
          _isLoadingRole = false;
        });
      }
    }
  }

  bool get _isAdmin => _role == 'admin' || _role == 'shop';

  int _calculateAcceptedTotal(List rawItems) {
    int total = 0;
    for (final raw in rawItems) {
      final map = Map<String, dynamic>.from(raw as Map);
      final bool isItemRejected = map['rejected'] == true;
      if (!isItemRejected) {
        total += (map['totalPrice'] as int?) ?? 0;
      }
    }
    return total;
  }

  String _computeOrderStatus(List rawItems, String currentStatus) {
    if (rawItems.isEmpty) return currentStatus;

    int rejectedCount = 0;
    for (final raw in rawItems) {
      final map = Map<String, dynamic>.from(raw as Map);
      if (map['rejected'] == true) {
        rejectedCount++;
      }
    }

    if (rejectedCount == rawItems.length) {
      return 'Rejected';
    }
    if (rejectedCount > 0) {
      return 'Partially Rejected';
    }
    return currentStatus == 'Rejected' || currentStatus == 'Partially Rejected'
        ? 'Pending'
        : currentStatus;
  }

  Future<void> _acceptEntireOrder(
    BuildContext context,
    DocumentReference orderRef,
    List rawItems,
    String currentPaymentStatus,
  ) async {
    if (!_isAdmin) return;

    final updatedItems = rawItems.map((raw) {
      final map = Map<String, dynamic>.from(raw as Map);
      map['rejected'] = false;
      map.remove('rejectReason');
      return map;
    }).toList();

    final int newTotal = _calculateAcceptedTotal(updatedItems);
    final String nextPaymentStatus = currentPaymentStatus == 'Paid'
        ? 'Paid'
        : 'Ready to Pay';

    try {
      await orderRef.update({
        'items': updatedItems,
        'totalAmount': newTotal,
        'status': 'Accepted',
        'paymentStatus': nextPaymentStatus,
        'rejectReason': FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Order Accepted! Customer can now pay.'),
          duration: Duration(seconds: 1),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Failed to accept order: $e')));
    }
  }

  Future<void> _toggleItemReject(
    BuildContext context,
    DocumentReference orderRef,
    List rawItems,
    int itemIndex,
  ) async {
    if (!_isAdmin) return;
    if (itemIndex < 0 || itemIndex >= rawItems.length) return;

    final targetMap = Map<String, dynamic>.from(rawItems[itemIndex] as Map);
    final bool currentlyRejected = targetMap['rejected'] == true;
    final String itemName = (targetMap['name'] ?? 'Item').toString();

    if (currentlyRejected) {
      final updatedItems = List.from(rawItems);
      targetMap['rejected'] = false;
      targetMap.remove('rejectReason');
      updatedItems[itemIndex] = targetMap;

      final int newTotal = _calculateAcceptedTotal(updatedItems);
      final String newStatus = _computeOrderStatus(updatedItems, 'Pending');

      try {
        await orderRef.update({
          'items': updatedItems,
          'totalAmount': newTotal,
          'status': newStatus,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Restored $itemName'),
            duration: const Duration(seconds: 1),
          ),
        );
      } catch (e) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to restore item: $e')));
      }
      return;
    }

    final reasonController = TextEditingController();
    final String? reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('Reject "$itemName"'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Why is this item unavailable / rejected?',
                style: TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonController,
                maxLines: 2,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: 'e.g. Out of stock, sold out...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final text = reasonController.text.trim();
                Navigator.pop(
                  dialogContext,
                  text.isEmpty ? 'Item unavailable' : text,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              child: const Text('Reject Item'),
            ),
          ],
        );
      },
    );

    reasonController.dispose();
    if (reason == null) return;

    final updatedItems = List.from(rawItems);
    targetMap['rejected'] = true;
    targetMap['rejectReason'] = reason;
    updatedItems[itemIndex] = targetMap;

    final int newTotal = _calculateAcceptedTotal(updatedItems);
    final String newStatus = _computeOrderStatus(updatedItems, 'Pending');

    try {
      await orderRef.update({
        'items': updatedItems,
        'totalAmount': newTotal,
        'status': newStatus,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$itemName marked as rejected'),
          duration: const Duration(seconds: 1),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Failed to reject item: $e')));
    }
  }

  Future<void> _launchPaymentApp(
    BuildContext context,
    String method,
    String shopPhone,
    int totalAmount,
  ) async {
    await Clipboard.setData(ClipboardData(text: shopPhone));

    Uri? appUri;
    if (method == 'KBZPay') {
      appUri = Uri.parse('kbzpay://');
    } else if (method == 'WavePay') {
      appUri = Uri.parse('wavepay://');
    }

    if (appUri != null) {
      try {
        final bool launched = await launchUrl(
          appUri,
          mode: LaunchMode.externalApplication,
        );
        if (!launched && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '$method app not found. Phone ($shopPhone) copied! Amount: $totalAmount MMK',
              ),
              duration: const Duration(seconds: 3),
            ),
          );
        }
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Could not open $method. Shop phone ($shopPhone) copied to clipboard!',
              ),
              duration: const Duration(seconds: 3),
            ),
          );
        }
      }
    }
  }

  Future<void> _showCustomerPaymentDialog(
    BuildContext context,
    DocumentReference orderRef,
    int totalAmount,
  ) async {
    String selectedMethod = 'KBZPay';
    final noteController = TextEditingController();

    final paymentOptions = [
      {
        'name': 'KBZPay',
        'subtitle': 'Mobile Wallet • 09-979799628',
        'icon': Icons.account_balance_wallet,
      },
      {
        'name': 'WavePay',
        'subtitle': 'Mobile Wallet • 09-979799628',
        'icon': Icons.phone_android,
      },
      {
        'name': 'Cash on Delivery',
        'subtitle': 'Pay cash when food arrives',
        'icon': Icons.payments_outlined,
      },
    ];

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Select Payment Option'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total Amount: $totalAmount MMK',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.deepOrange,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ...paymentOptions.map((opt) {
                      final String name = opt['name'].toString();
                      final String subtitle = opt['subtitle'].toString();
                      final IconData iconData = opt['icon'] as IconData;
                      final bool isSelected = selectedMethod == name;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? Colors.orange.shade50
                              : Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected
                                ? Colors.deepOrange
                                : Colors.grey.shade300,
                            width: isSelected ? 1.5 : 1,
                          ),
                        ),
                        child: ListTile(
                          dense: true,
                          leading: Icon(
                            iconData,
                            color: isSelected
                                ? Colors.deepOrange
                                : Colors.grey.shade700,
                          ),
                          title: Text(
                            name,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            subtitle,
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: Icon(
                            isSelected
                                ? Icons.radio_button_checked
                                : Icons.radio_button_off,
                            color: isSelected ? Colors.deepOrange : Colors.grey,
                          ),
                          onTap: () {
                            setDialogState(() {
                              selectedMethod = name;
                            });
                          },
                        ),
                      );
                    }),
                    if (selectedMethod != 'Cash on Delivery') ...[
                      const SizedBox(height: 6),
                      TextField(
                        controller: noteController,
                        decoration: InputDecoration(
                          hintText: 'Last 4 digits / transaction note',
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.deepOrange,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Confirm Payment'),
                ),
              ],
            );
          },
        );
      },
    );

    final String note = noteController.text.trim();
    noteController.dispose();

    if (confirmed != true) return;

    final String newPaymentStatus = selectedMethod == 'Cash on Delivery'
        ? 'Unpaid (COD)'
        : 'Pending Verification';
    final String shopPhone = selectedMethod == 'KBZPay'
        ? '09123456789'
        : '09987654321';

    try {
      await orderRef.update({
        'paymentMethod': selectedMethod,
        'paymentStatus': newPaymentStatus,
        'paymentNote': note,
        'paidAt': FieldValue.serverTimestamp(),
      });

      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Payment submitted via $selectedMethod!'),
          duration: const Duration(seconds: 2),
        ),
      );

      if (selectedMethod == 'KBZPay' || selectedMethod == 'WavePay') {
        await _launchPaymentApp(
          context,
          selectedMethod,
          shopPhone,
          totalAmount,
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to submit payment: $e')));
    }
  }

  Future<void> _markAsPaidByAdmin(
    BuildContext context,
    DocumentReference orderRef,
  ) async {
    if (!_isAdmin) return;

    try {
      await orderRef.update({
        'paymentStatus': 'Paid',
        'paidAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Payment marked as Paid!'),
          duration: Duration(seconds: 1),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update payment status: $e')),
      );
    }
  }

  Future<void> _deleteOrder(
    BuildContext context,
    DocumentReference orderRef,
    String orderShortId,
  ) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete Order'),
          content: Text(
            'Are you sure you want to delete Order #$orderShortId?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    try {
      await orderRef.delete();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Order #$orderShortId deleted!'),
          duration: const Duration(seconds: 1),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Failed to delete order: $e')));
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'Accepted':
        return Colors.green;
      case 'Rejected':
        return Colors.red;
      case 'Partially Rejected':
        return Colors.amber.shade800;
      default:
        return Colors.deepOrange;
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Orders'),
          backgroundColor: Colors.deepOrange,
          foregroundColor: Colors.white,
        ),
        body: const Center(child: Text('Please login first to view orders.')),
      );
    }

    if (_isLoadingRole) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Orders'),
          backgroundColor: Colors.deepOrange,
          foregroundColor: Colors.white,
        ),
        body: const Center(
          child: CircularProgressIndicator(color: Colors.deepOrange),
        ),
      );
    }

    final ordersStream = _isAdmin
        ? FirebaseFirestore.instance.collection('orders').snapshots()
        : FirebaseFirestore.instance
              .collection('orders')
              .where('userId', isEqualTo: user.uid)
              .snapshots();

    return Scaffold(
      appBar: AppBar(
        title: Text(_isAdmin ? 'Shop Orders (Admin)' : 'My Orders'),
        backgroundColor: Colors.deepOrange,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Payment History',
            icon: const Icon(Icons.history),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      PaymentHistoryPage(userId: user.uid, isAdmin: _isAdmin),
                ),
              );
            },
          ),
        ],
      ),
      body: StreamBuilder(
        stream: ordersStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.deepOrange),
            );
          }

          final docs = (snapshot.data as QuerySnapshot?)?.docs ?? [];
          if (docs.isEmpty) {
            return Center(
              child: Text(
                _isAdmin ? 'No customer orders yet!' : 'No orders yet!',
                style: const TextStyle(fontSize: 16, color: Colors.grey),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final doc = docs[index];
              final data = doc.data() as Map<String, dynamic>;
              final List items = (data['items'] as List?) ?? [];
              final int totalAmount = (data['totalAmount'] as int?) ?? 0;
              final String status = (data['status'] ?? 'Pending').toString();
              final String userEmail = (data['userEmail'] ?? '').toString();
              final String phone = (data['phone'] ?? '').toString();
              final String deliveryAddress = (data['deliveryAddress'] ?? '')
                  .toString();
              final String paymentMethod =
                  (data['paymentMethod'] ?? 'Not Selected').toString();
              final String paymentStatus =
                  (data['paymentStatus'] ?? 'Awaiting Admin Approval')
                      .toString();
              final String paymentNote = (data['paymentNote'] ?? '').toString();
              final Color statusColor = _getStatusColor(status);
              final String shortId = doc.id.length >= 6
                  ? doc.id.substring(0, 6)
                  : doc.id;
              final bool canCustomerPay =
                  !_isAdmin &&
                  status == 'Accepted' &&
                  paymentStatus != 'Paid' &&
                  paymentStatus != 'Pending Verification';

              return Card(
                margin: const EdgeInsets.only(bottom: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Order #$shortId',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: statusColor.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: statusColor),
                                ),
                                child: Text(
                                  status,
                                  style: TextStyle(
                                    color: statusColor,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: () => _deleteOrder(
                                  context,
                                  doc.reference,
                                  shortId,
                                ),
                                tooltip: 'Delete Order',
                                icon: const Icon(
                                  Icons.delete_outline,
                                  color: Colors.red,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      if (userEmail.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Customer: $userEmail',
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 13,
                          ),
                        ),
                      ],
                      if (phone.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Phone: $phone',
                          style: const TextStyle(
                            color: Colors.black87,
                            fontSize: 13,
                          ),
                        ),
                      ],
                      if (deliveryAddress.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Address: $deliveryAddress',
                          style: const TextStyle(
                            color: Colors.black87,
                            fontSize: 13,
                          ),
                        ),
                      ],
                      const Divider(height: 18),
                      const Text(
                        'Ordered Items:',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ...List.generate(items.length, (i) {
                        final map = Map<String, dynamic>.from(items[i] as Map);
                        final String name = (map['name'] ?? '').toString();
                        final int qty = (map['quantity'] as int?) ?? 1;
                        final int itemTotal = (map['totalPrice'] as int?) ?? 0;
                        final bool isItemRejected = map['rejected'] == true;
                        final String itemReason = (map['rejectReason'] ?? '')
                            .toString();

                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: isItemRejected
                                ? Colors.red.shade50
                                : Colors.grey.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isItemRejected
                                  ? Colors.red.shade200
                                  : Colors.grey.shade200,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      '• $name x$qty ($itemTotal MMK)',
                                      style: TextStyle(
                                        decoration: isItemRejected
                                            ? TextDecoration.lineThrough
                                            : TextDecoration.none,
                                        color: isItemRejected
                                            ? Colors.red.shade800
                                            : Colors.black87,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  if (_isAdmin)
                                    TextButton(
                                      onPressed: () => _toggleItemReject(
                                        context,
                                        doc.reference,
                                        items,
                                        i,
                                      ),
                                      style: TextButton.styleFrom(
                                        foregroundColor: isItemRejected
                                            ? Colors.green.shade700
                                            : Colors.red,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                        minimumSize: Size.zero,
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      child: Text(
                                        isItemRejected
                                            ? 'Undo Reject'
                                            : 'Reject',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              if (isItemRejected && itemReason.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Reason: $itemReason',
                                  style: TextStyle(
                                    color: Colors.red.shade700,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      }),
                      const SizedBox(height: 6),
                      Text(
                        'Total Amount: $totalAmount MMK',
                        style: const TextStyle(
                          color: Colors.deepOrange,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Payment: $paymentMethod ($paymentStatus)',
                        style: TextStyle(
                          color: paymentStatus == 'Paid'
                              ? Colors.green.shade700
                              : Colors.black87,
                          fontWeight: FontWeight.w500,
                          fontSize: 13,
                        ),
                      ),
                      if (paymentNote.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Note: $paymentNote',
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                        ),
                      ],
                      if (canCustomerPay) ...[
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () => _showCustomerPaymentDialog(
                              context,
                              doc.reference,
                              totalAmount,
                            ),
                            icon: const Icon(Icons.payment),
                            label: Text('Pay Now ($totalAmount MMK)'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.deepOrange,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ),
                      ],
                      if (_isAdmin) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: status == 'Accepted'
                                ? null
                                : () => _acceptEntireOrder(
                                    context,
                                    doc.reference,
                                    items,
                                    paymentStatus,
                                  ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              foregroundColor: Colors.white,
                            ),
                            child: const Text('Accept Remaining Order'),
                          ),
                        ),
                        if (paymentStatus != 'Paid') ...[
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: OutlinedButton(
                              onPressed: () =>
                                  _markAsPaidByAdmin(context, doc.reference),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.green.shade700,
                                side: BorderSide(color: Colors.green.shade700),
                              ),
                              child: const Text('Mark as Paid'),
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class PaymentHistoryPage extends StatelessWidget {
  final String userId;
  final bool isAdmin;

  const PaymentHistoryPage({
    super.key,
    required this.userId,
    required this.isAdmin,
  });

  String _formatTimestamp(dynamic ts) {
    if (ts is! Timestamp) return 'Just now';
    final dt = ts.toDate().toLocal();
    final day = dt.day.toString().padLeft(2, '0');
    final month = dt.month.toString().padLeft(2, '0');
    final year = dt.year.toString();
    final hour = dt.hour.toString().padLeft(2, '0');
    final minute = dt.minute.toString().padLeft(2, '0');
    return '$day/$month/$year $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final stream = isAdmin
        ? FirebaseFirestore.instance.collection('orders').snapshots()
        : FirebaseFirestore.instance
              .collection('orders')
              .where('userId', isEqualTo: userId)
              .snapshots();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Payment History'),
        backgroundColor: Colors.deepOrange,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder(
        stream: stream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.deepOrange),
            );
          }

          final rawDocs = (snapshot.data as QuerySnapshot?)?.docs ?? [];
          final docs = rawDocs.where((doc) {
            final data = doc.data() as Map<String, dynamic>;
            final String pStatus =
                (data['paymentStatus'] ?? 'Awaiting Admin Approval').toString();
            return pStatus != 'Awaiting Admin Approval';
          }).toList();

          if (docs.isEmpty) {
            return const Center(
              child: Text(
                'No payment history yet!',
                style: TextStyle(fontSize: 16, color: Colors.grey),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final doc = docs[index];
              final data = doc.data() as Map<String, dynamic>;
              final String shortId = doc.id.length >= 6
                  ? doc.id.substring(0, 6)
                  : doc.id;
              final int totalAmount = (data['totalAmount'] as int?) ?? 0;
              final String paymentMethod =
                  (data['paymentMethod'] ?? 'Not Selected').toString();
              final String paymentStatus = (data['paymentStatus'] ?? '')
                  .toString();
              final String paymentNote = (data['paymentNote'] ?? '').toString();
              final String userEmail = (data['userEmail'] ?? '').toString();
              final String timeText = _formatTimestamp(
                data['paidAt'] ?? data['createdAt'],
              );
              final bool isPaid = paymentStatus == 'Paid';

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Order #$shortId • $paymentMethod',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            paymentStatus,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: isPaid
                                  ? Colors.green.shade700
                                  : Colors.deepOrange,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Amount: $totalAmount MMK',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      if (isAdmin && userEmail.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Customer: $userEmail',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                      if (paymentNote.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Note: $paymentNote',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Text(
                        timeText,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
