import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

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
      final loadedRole =
          (data?['role'] ?? 'customer').toString().toLowerCase();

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
  ) async {
    if (!_isAdmin) return;

    final updatedItems = rawItems.map((raw) {
      final map = Map<String, dynamic>.from(raw as Map);
      map['rejected'] = false;
      map.remove('rejectReason');
      return map;
    }).toList();

    final int newTotal = _calculateAcceptedTotal(updatedItems);

    try {
      await orderRef.update({
        'items': updatedItems,
        'totalAmount': newTotal,
        'status': 'Accepted',
        'rejectReason': FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Order Accepted!'),
          duration: Duration(seconds: 1),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to accept order: $e')),
      );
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to restore item: $e')),
        );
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to reject item: $e')),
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to delete order: $e')),
      );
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
        body: const Center(
          child: Text('Please login first to view orders.'),
        ),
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
      ),
      body: StreamBuilder(
        stream: ordersStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.deepOrange),
            );
          }

          final docs = snapshot.data?.docs ?? [];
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
              final Color statusColor = _getStatusColor(status);
              final String shortId = doc.id.length >= 6
                  ? doc.id.substring(0, 6)
                  : doc.id;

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
                                  color: statusColor.withOpacity(0.1),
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
                                onPressed: () =>
                                    _deleteOrder(context, doc.reference, shortId),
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
                        final String itemReason =
                            (map['rejectReason'] ?? '').toString();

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
                                        isItemRejected ? 'Undo Reject' : 'Reject',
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
                                    ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              foregroundColor: Colors.white,
                            ),
                            child: const Text('Accept Remaining Order'),
                          ),
                        ),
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