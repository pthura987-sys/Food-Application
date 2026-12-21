import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'login_page.dart';
import 'food_detail_page.dart';
import 'orders_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  int selectedIndex = 0;
  String? selectedCategory;
  final TextEditingController searchController = TextEditingController();
  final TextEditingController phoneController = TextEditingController();
  final TextEditingController addressController = TextEditingController();

  final categories = [
    {'name': 'Fast Food', 'icon': '🍔'},
    {'name': 'Chicken', 'icon': '🍗'},
    {'name': 'Asian Food', 'icon': '🍜'},
    {'name': 'Dessert', 'icon': '🍰'},
    {'name': 'Japanese Food', 'icon': '🍣'},
  ];

  final foods = [
    {
      'name': 'Cheese Burger',
      'category': 'Fast Food',
      'price': '3500 MMK',
      'icon': '🍔',
      'description':
          'Juicy beef patty with melted cheddar cheese and fresh veggies.',
    },
    {
      'name': 'Crispy Fried Chicken',
      'category': 'Chicken',
      'price': '4000 MMK',
      'icon': '🍗',
      'description':
          'Golden crunchy fried chicken seasoned with special spices.',
    },
    {
      'name': 'Chicken Noodle Soup',
      'category': 'Asian Food',
      'price': '3000 MMK',
      'icon': '🍜',
      'description': 'Warm savory noodle soup with tender chicken and herbs.',
    },
    {
      'name': 'Chocolate Cake',
      'category': 'Dessert',
      'price': '2500 MMK',
      'icon': '🍰',
      'description': 'Rich and moist chocolate layer cake for sweet lovers.',
    },
    {
      'name': 'Salmon Sushi Set',
      'category': 'Japanese Food',
      'price': '6500 MMK',
      'icon': '🍣',
      'description':
          'Fresh salmon sushi rolls served with soy sauce and wasabi.',
    },
    {
      'name': 'French Fries',
      'category': 'Fast Food',
      'price': '2000 MMK',
      'icon': '🍟',
      'description': 'Crispy golden potato fries with a pinch of salt.',
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadSavedCustomerInfo();
  }

  User? get _currentUser => FirebaseAuth.instance.currentUser;

  CollectionReference<Map<String, dynamic>>? get _cartCollection {
    final user = _currentUser;
    if (user == null) return null;
    return _firestore.collection('users').doc(user.uid).collection('cart');
  }

  Future<void> _loadSavedCustomerInfo() async {
    final user = _currentUser;
    if (user == null) return;

    try {
      final doc = await _firestore.collection('users').doc(user.uid).get();
      final data = doc.data();
      if (data == null || !mounted) return;

      final String savedPhone = (data['phone'] ?? '').toString();
      final String savedAddress = (data['deliveryAddress'] ?? '').toString();

      if (phoneController.text.trim().isEmpty && savedPhone.isNotEmpty) {
        phoneController.text = savedPhone;
      }
      if (addressController.text.trim().isEmpty && savedAddress.isNotEmpty) {
        addressController.text = savedAddress;
      }
    } catch (_) {
      // Profile data မရှိသေးရင်လည်း ကိုယ်တိုင် ရိုက်ထည့်လို့ ရပါတယ်
    }
  }

  int _parseUnitPrice(String? priceText) {
    if (priceText == null) return 0;
    final digitsOnly = priceText.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(digitsOnly) ?? 0;
  }

  int _getItemTotalPrice(Map item) {
    if (item['totalPrice'] is int) {
      return item['totalPrice'] as int;
    }
    final int qty = (item['quantity'] as int?) ?? 1;
    final int unit = (item['unitPrice'] is int)
        ? item['unitPrice'] as int
        : _parseUnitPrice(item['price']?.toString());
    return unit * qty;
  }

  List<Map<String, String>> get filteredFoods {
    final query = searchController.text.trim().toLowerCase();

    return foods.where((food) {
      final name = (food['name'] ?? '').toString().toLowerCase();
      final category = (food['category'] ?? '').toString();
      final description = (food['description'] ?? '').toString().toLowerCase();

      final matchesCategory =
          selectedCategory == null || category == selectedCategory;
      final matchesSearch =
          query.isEmpty ||
          name.contains(query) ||
          category.toLowerCase().contains(query) ||
          description.contains(query);

      return matchesCategory && matchesSearch;
    }).toList();
  }

  void onItemTapped(int index) {
    setState(() {
      selectedIndex = index;
    });
  }

  void toggleCategory(String categoryName) {
    setState(() {
      if (selectedCategory == categoryName) {
        selectedCategory = null;
      } else {
        selectedCategory = categoryName;
      }
      if (selectedIndex == 0) {
        searchController.clear();
        selectedIndex = 1;
      }
    });
  }

  Future<void> openFoodDetail(Map food) async {
    final stringFood = <String, String>{
      'name': (food['name'] ?? '').toString(),
      'category': (food['category'] ?? '').toString(),
      'price': (food['price'] ?? '').toString(),
      'icon': (food['icon'] ?? '🍽️').toString(),
      'description': (food['description'] ?? '').toString(),
    };
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => FoodDetailPage(food: stringFood)),
    );
  }

  Future<void> addToCartFirestore(Map food) async {
    final user = _currentUser;
    final cartRef = _cartCollection;
    if (user == null || cartRef == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please login first to add items to cart!'),
          duration: Duration(seconds: 1),
        ),
      );
      return;
    }

    final int unitPrice = _parseUnitPrice(food['price']?.toString());

    try {
      await cartRef.add({
        'name': food['name'] ?? '',
        'category': food['category'] ?? '',
        'price': food['price'] ?? '$unitPrice MMK',
        'unitPrice': unitPrice,
        'quantity': 1,
        'totalPrice': unitPrice,
        'icon': food['icon'] ?? '🍽️',
        'userId': user.uid,
        'addedAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${food['name']} added to cart!'),
          duration: const Duration(seconds: 1),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to add to cart: $e'),
          duration: const Duration(seconds: 1),
        ),
      );
    }
  }

  Future<void> _placeOrder(
    BuildContext sheetContext,
    List docs,
    void Function(void Function()) setSheetState,
    void Function(bool) setSubmitting,
  ) async {
    final user = _currentUser;
    final cartRef = _cartCollection;
    if (user == null || cartRef == null || docs.isEmpty) return;

    final String phone = phoneController.text.trim();
    final String address = addressController.text.trim();

    if (phone.isEmpty || address.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter your phone number and delivery address!'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    setSheetState(() {
      setSubmitting(true);
    });

    int totalAmount = 0;
    final orderItems = [];

    for (final doc in docs) {
      final item = Map.from(doc.data() as Map);
      final int qty = (item['quantity'] as int?) ?? 1;
      final int unitPrice = (item['unitPrice'] is int)
          ? item['unitPrice'] as int
          : _parseUnitPrice(item['price']?.toString());
      final int itemTotal = _getItemTotalPrice(item);

      totalAmount += itemTotal;
      orderItems.add({
        'name': item['name'] ?? '',
        'category': item['category'] ?? '',
        'icon': item['icon'] ?? '🍽️',
        'unitPrice': unitPrice,
        'quantity': qty,
        'totalPrice': itemTotal,
      });
    }

    try {
      await _firestore.collection('users').doc(user.uid).set({
        'phone': phone,
        'deliveryAddress': address,
      }, SetOptions(merge: true));

      await _firestore.collection('orders').add({
        'userId': user.uid,
        'userEmail': user.email ?? '',
        'phone': phone,
        'deliveryAddress': address,
        'items': orderItems,
        'totalAmount': totalAmount,
        'status': 'Pending',
        'paymentMethod': null,
        'paymentStatus': 'Awaiting Admin Approval',
        'paymentNote': '',
        'createdAt': FieldValue.serverTimestamp(),
      });

      final batch = _firestore.batch();
      for (final doc in docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();

      if (!mounted) return;
      if (!sheetContext.mounted) return;
      if (Navigator.canPop(sheetContext)) {
        Navigator.pop(sheetContext);
      }
      ScaffoldMessenger.of(sheetContext).showSnackBar(
        const SnackBar(
          content: Text(
            'Order placed! Waiting for shop/admin acceptance before payment.',
          ),
          duration: Duration(seconds: 2),
        ),
      );
    } catch (e) {
      setSheetState(() {
        setSubmitting(false);
      });
      if (!mounted) return;
      if (!sheetContext.mounted) return;
      ScaffoldMessenger.of(sheetContext).showSnackBar(
        SnackBar(
          content: Text('Failed to place order: $e'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _openCartSheet() {
    final cartRef = _cartCollection;
    if (cartRef == null) return;
    _loadSavedCustomerInfo();

    bool isSubmittingOrder = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return AnimatedPadding(
              duration: const Duration(milliseconds: 120),
              curve: Curves.easeOut,
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
              ),
              child: SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: StreamBuilder(
                    stream: cartRef
                        .orderBy('addedAt', descending: true)
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting &&
                          !isSubmittingOrder) {
                        return const SizedBox(
                          height: 160,
                          child: Center(
                            child: CircularProgressIndicator(
                              color: Colors.deepOrange,
                            ),
                          ),
                        );
                      }

                      final docs =
                          (snapshot.data as QuerySnapshot?)?.docs ?? [];
                      int totalAmount = 0;
                      for (final doc in docs) {
                        totalAmount += _getItemTotalPrice(
                          Map.from(doc.data() as Map),
                        );
                      }

                      if (docs.isEmpty && !isSubmittingOrder) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 28),
                          child: Center(
                            child: Text(
                              'Your cart is empty!',
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.grey,
                              ),
                            ),
                          ),
                        );
                      }

                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'My Cart',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                '${docs.length} items',
                                style: const TextStyle(color: Colors.grey),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxHeight: 160),
                            child: ListView.builder(
                              shrinkWrap: true,
                              itemCount: docs.length,
                              itemBuilder: (context, index) {
                                final doc = docs[index];
                                final item = Map.from(doc.data() as Map);
                                final int qty = (item['quantity'] as int?) ?? 1;
                                final int itemTotal = _getItemTotalPrice(item);

                                return ListTile(
                                  dense: true,
                                  leading: Text(
                                    (item['icon'] ?? '🍽️').toString(),
                                    style: const TextStyle(fontSize: 26),
                                  ),
                                  title: Text((item['name'] ?? '').toString()),
                                  subtitle: Text('Qty: $qty • $itemTotal MMK'),
                                  trailing: IconButton(
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      color: Colors.red,
                                    ),
                                    onPressed: isSubmittingOrder
                                        ? null
                                        : () async {
                                            await doc.reference.delete();
                                          },
                                  ),
                                );
                              },
                            ),
                          ),
                          const Divider(),
                          const SizedBox(height: 6),
                          TextField(
                            controller: phoneController,
                            enabled: !isSubmittingOrder,
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.next,
                            decoration: InputDecoration(
                              labelText: 'Phone Number',
                              hintText: 'e.g. 09-979799628',
                              prefixIcon: const Icon(Icons.phone),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: addressController,
                            enabled: !isSubmittingOrder,
                            maxLines: 2,
                            decoration: InputDecoration(
                              labelText: 'Delivery Address',
                              hintText: 'Street, Township, Building / Room no.',
                              prefixIcon: const Icon(Icons.location_on),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Payment will be available after shop accepts your order.',
                            style: TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Total Amount',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                '$totalAmount MMK',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.deepOrange,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton(
                              onPressed: isSubmittingOrder
                                  ? null
                                  : () => _placeOrder(
                                      sheetContext,
                                      docs,
                                      setSheetState,
                                      (val) => isSubmittingOrder = val,
                                    ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.deepOrange,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: isSubmittingOrder
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        color: Colors.white,
                                        strokeWidth: 2.5,
                                      ),
                                    )
                                  : const Text(
                                      'Place Order',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const LoginPage()),
    );
  }

  Widget buildFoodCard(Map food) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => openFoodDetail(food),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(16),
                ),
                alignment: Alignment.center,
                child: Text(
                  (food['icon'] ?? '🍽️').toString(),
                  style: const TextStyle(fontSize: 38),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (food['name'] ?? '').toString(),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      (food['category'] ?? '').toString(),
                      style: const TextStyle(fontSize: 13, color: Colors.grey),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      (food['price'] ?? '').toString(),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Colors.deepOrange,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton.filled(
                onPressed: () => addToCartFirestore(food),
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0xFFFF7043),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                tooltip: 'Add to Cart',
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget buildSearchResult() {
    final results = filteredFoods as List;

    if (results.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No matching food found!',
            style: TextStyle(fontSize: 16, color: Colors.grey),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          selectedCategory != null
              ? '$selectedCategory (${results.length})'
              : 'Search Results (${results.length})',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        ...results.map((food) => buildFoodCard(food as Map)),
      ],
    );
  }

  Widget buildCategories() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Categories',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            if (selectedCategory != null)
              TextButton(
                onPressed: () {
                  setState(() {
                    selectedCategory = null;
                  });
                },
                child: const Text('Clear'),
              ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 100,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: categories.length,
            itemBuilder: (context, index) {
              final cat = categories[index];
              final isSelected = selectedCategory == cat['name'];

              return GestureDetector(
                onTap: () => toggleCategory(cat['name'].toString()),
                child: Container(
                  width: 95,
                  margin: const EdgeInsets.only(right: 12),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? Colors.deepOrange
                        : Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isSelected
                          ? Colors.deepOrange
                          : Colors.orange.shade200,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        cat['icon'].toString(),
                        style: const TextStyle(fontSize: 30),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        cat['name'].toString(),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isSelected ? Colors.white : Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget buildFoodContent() {
    final hasSearchText = searchController.text.trim().isNotEmpty;
    final hasCategory = selectedCategory != null;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: searchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search food or category...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: hasSearchText
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        searchController.clear();
                        setState(() {});
                      },
                    )
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 20),
          buildCategories(),
          const SizedBox(height: 20),
          if (hasSearchText || hasCategory)
            buildSearchResult()
          else ...[
            const Text(
              'Popular Foods',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            ...foods.map((food) => buildFoodCard(food)),
          ],
        ],
      ),
    );
  }

  Widget buildHomePage() {
    final user = _currentUser;
    final displayName =
        user?.email?.split('@').first.replaceAll('.', ' ').trim() ??
        'Food Lover';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Hello, ${displayName.isEmpty ? 'Food Lover' : displayName}',
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          const Text(
            'What would you like to eat today?',
            style: TextStyle(fontSize: 15, color: Colors.grey),
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFF7043), Color(0xFFFFA726)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Good food,\ngood mood!',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 25,
                          height: 1.1,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Fresh meals delivered with care',
                        style: TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 82,
                  height: 82,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  alignment: Alignment.center,
                  child: const Text('🍱', style: TextStyle(fontSize: 46)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          buildCategories(),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Popular Today',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              TextButton(
                onPressed: () {
                  setState(() {
                    selectedCategory = null;
                    searchController.clear();
                    selectedIndex = 1;
                  });
                },
                child: const Text('View Menu'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...foods.take(3).map((food) => buildFoodCard(food)),
        ],
      ),
    );
  }

  Widget buildContactPage() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.support_agent, size: 64, color: Colors.deepOrange),
            SizedBox(height: 16),
            Text(
              'Contact Us',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 8),
            Text(
              'Phone: +95 9 123 456 789\nEmail: support@foodapp.com',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildAboutPage() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.restaurant_menu, size: 64, color: Colors.deepOrange),
            SizedBox(height: 16),
            Text(
              'About Food App',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 8),
            Text(
              'Order fresh and delicious meals quickly with our Flutter food ordering app.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    searchController.dispose();
    phoneController.dispose();
    addressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = _currentUser;
    final cartRef = _cartCollection;
    const pageTitles = ['Home', 'Menu', 'Contact', 'About'];

    final pages = [
      buildHomePage(),
      buildFoodContent(),
      buildContactPage(),
      buildAboutPage(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(pageTitles[selectedIndex]),
            if (user?.email != null)
              Text(user!.email!, style: const TextStyle(fontSize: 12)),
          ],
        ),
        backgroundColor: Colors.deepOrange,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const OrdersPage()),
              );
            },
            tooltip: 'Orders',
            icon: const Icon(Icons.receipt_long),
          ),
          if (cartRef != null)
            StreamBuilder(
              stream: cartRef.snapshots(),
              builder: (context, snapshot) {
                final count =
                    (snapshot.data as QuerySnapshot?)?.docs.length ?? 0;
                return IconButton(
                  onPressed: _openCartSheet,
                  icon: Badge(
                    isLabelVisible: count > 0,
                    label: Text('$count'),
                    child: const Icon(Icons.shopping_cart),
                  ),
                );
              },
            )
          else
            IconButton(
              onPressed: _openCartSheet,
              icon: const Icon(Icons.shopping_cart),
            ),
          IconButton(
            onPressed: _logout,
            tooltip: 'Logout',
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: pages[selectedIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: onItemTapped,
        backgroundColor: Colors.white,
        indicatorColor: Colors.deepOrange.withValues(alpha: 0.12),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(
            icon: Icon(Icons.restaurant_menu),
            label: 'Menu',
          ),
          NavigationDestination(icon: Icon(Icons.phone), label: 'Contact'),
          NavigationDestination(icon: Icon(Icons.info), label: 'About'),
        ],
      ),
    );
  }
}
