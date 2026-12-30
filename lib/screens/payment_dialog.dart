import 'package:android_intent_plus/android_intent.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

Future<void> showOrderPaymentDialog(
  BuildContext context,
  DocumentReference orderRef,
  int totalAmount,
) async {
  final Map<String, dynamic> accountData;
  try {
    final settings = await FirebaseFirestore.instance
        .collection('appSettings')
        .doc('paymentAccounts')
        .get();
    accountData = settings.data() ?? <String, dynamic>{};
  } catch (error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Could not load payment options: $error')),
    );
    return;
  }
  if (!context.mounted) return;

  Map<String, dynamic> wallet(String method) {
    final rawAccount = accountData[method];
    return rawAccount is Map
        ? Map<String, dynamic>.from(rawAccount)
        : <String, dynamic>{};
  }

  final paymentOptions = <Map<String, dynamic>>[];
  for (final method in ['KBZPay', 'WavePay']) {
    final account = wallet(method);
    final phone = (account['phone'] ?? '').toString().trim();
    if (phone.isEmpty) continue;
    final accountName = (account['accountName'] ?? '').toString().trim();
    paymentOptions.add({
      'name': method,
      'subtitle': accountName.isEmpty ? phone : '$accountName • $phone',
      'phone': phone,
      'icon': method == 'KBZPay'
          ? Icons.account_balance_wallet
          : Icons.phone_android,
    });
  }
  paymentOptions.add({
    'name': 'Cash on Delivery',
    'subtitle': 'Pay cash when food arrives',
    'icon': Icons.payments_outlined,
  });

  String selectedMethod = paymentOptions.first['name'].toString();
  final noteController = TextEditingController();
  bool? confirmed;
  var note = '';
  try {
    confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Order Accepted! Select Payment'),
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
                    const SizedBox(height: 6),
                    const Text(
                      'Wallet transfers are checked manually by the shop. '
                      'Use the account shown above and add your transaction reference.',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    const SizedBox(height: 12),
                    ...paymentOptions.map((option) {
                      final name = option['name'].toString();
                      final isSelected = selectedMethod == name;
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
                            option['icon'] as IconData,
                            color: isSelected
                                ? Colors.deepOrange
                                : Colors.grey.shade700,
                          ),
                          title: Text(
                            name,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            option['subtitle'].toString(),
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: Icon(
                            isSelected
                                ? Icons.radio_button_checked
                                : Icons.radio_button_off,
                            color: isSelected ? Colors.deepOrange : Colors.grey,
                          ),
                          onTap: () {
                            setDialogState(() => selectedMethod = name);
                          },
                        ),
                      );
                    }),
                    if (selectedMethod != 'Cash on Delivery') ...[
                      const SizedBox(height: 6),
                      TextField(
                        controller: noteController,
                        decoration: InputDecoration(
                          labelText: 'Transaction reference (optional)',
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
                  child: Text(
                    selectedMethod == 'Cash on Delivery'
                        ? 'Confirm COD'
                        : 'Continue to Wallet',
                  ),
                ),
              ],
            );
          },
        );
      },
    );
    note = noteController.text.trim();
  } finally {
    noteController.dispose();
  }
  if (confirmed != true) return;

  final paymentStatus = selectedMethod == 'Cash on Delivery'
      ? 'Unpaid (COD)'
      : 'Pending Verification';
  final shopPhone =
      paymentOptions
          .firstWhere((option) => option['name'] == selectedMethod)['phone']
          ?.toString() ??
      '';

  if ((selectedMethod == 'KBZPay' || selectedMethod == 'WavePay') &&
      shopPhone.isNotEmpty &&
      context.mounted) {
    await _launchPaymentApp(context, selectedMethod, shopPhone, totalAmount);
  }

  try {
    await orderRef.update({
      'paymentMethod': selectedMethod,
      'paymentStatus': paymentStatus,
      'paymentNote': note,
      'paymentSubmittedAt': FieldValue.serverTimestamp(),
    });

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            selectedMethod == 'Cash on Delivery'
                ? 'Cash on Delivery selected.'
                : 'Payment details saved. Complete the transfer and wait for shop verification.',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not save payment details. The wallet will still open: $error',
          ),
        ),
      );
    }
  }
}

Future<void> _launchPaymentApp(
  BuildContext context,
  String method,
  String shopPhone,
  int totalAmount,
) async {
  await Clipboard.setData(ClipboardData(text: shopPhone));

  final packageName = switch (method) {
    'KBZPay' => 'com.kbzbank.kpaycustomer',
    'WavePay' => 'mm.com.wavemoney.wavepay',
    _ => null,
  };
  final Uri? appUri = switch (method) {
    'KBZPay' => Uri.parse('kbzpay://'),
    'WavePay' => Uri.parse('wavepay://'),
    _ => null,
  };
  if (defaultTargetPlatform == TargetPlatform.android && packageName != null) {
    try {
      final launcherIntent = AndroidIntent(
        action: 'android.intent.action.MAIN',
        category: 'android.intent.category.LAUNCHER',
        package: packageName,
      );
      final activity = await launcherIntent.getResolvedActivity();
      if (activity == null) {
        throw StateError('$method is not installed');
      }

      await AndroidIntent(
        action: 'android.intent.action.MAIN',
        package: activity.packageName,
        componentName: activity.activityName,
      ).launch();
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not open $method. Check that the app is installed. '
              'Phone ($shopPhone) copied. Amount: $totalAmount MMK. $error',
            ),
          ),
        );
      }
    }
    return;
  }

  if (appUri == null) return;
  try {
    final launched = await launchUrl(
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
