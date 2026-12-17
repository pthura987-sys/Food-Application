import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'food_detail_page.dart';
import 'login_page.dart';
import 'orders_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int selectedIndex = 0;
  String? selectedCategory;
  final searchController = TextEditingController();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  User? get _currentUser => _auth.currentUser;

  CollectionReference? get _cartCollection {
    final uid = _currentUser?.uid;
    if (uid == null) return null;
    return _firestore.collection('users').doc(uid).collection('cart');
  }

  int _parseUnitPrice(String? rawPrice) {
    if (rawPrice == null) return 0;
    final digitsOnly = rawPrice.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(digitsOnly) ?? 0;
  }

  int _getItemTotalPrice(Map<String, dynamic> item) {
    if (item['totalPrice'] is int) {
      return item['totalPrice'] as int;
    }
    final int qty = (item['quantity'] as int?) ?? 1;
    final int unit = (item['unitPrice'] is int)
        ? item['unitPrice'] as int
        : _parseUnitPrice(item['price']?.toString());
    return unit * qty;
  }

  final foods = [
    {
      'name': 'Burger',
      'category': 'Fast Food',
      'price': '5000 MMK',
      'icon': '🍔',
      'description':
          'Juicy grilled beef patty with fresh lettuce, tomato, and special sauce in a toasted bun.',
    },
    {
      'name': 'Cheese Burger',
      'category': 'Fast Food',
      'price': '6500 MMK',
      'icon': '🍔',
      'description':
          'Classic burger topped with melted cheddar cheese, pickles, and savory house sauce.',
    },
    {
      'name': 'Pizza',
      'category': 'Italian Food',
      'price': '12000 MMK',
      'icon': '🍕',
      'description':
          'Oven-baked crispy crust layered with rich tomato sauce, mozzarella cheese, and toppings.',
    },
    {
      'name': 'Fried Chicken',
      'category': 'Chicken',
      'price': '8000 MMK',
      'icon': '🍗',
      'description':
          'Golden, crispy fried chicken seasoned with aromatic herbs and spices.',
    },
    {
      'name': 'Noodles',
      'category': 'Asian Food',
      'price': '4000 MMK',
      'icon': '🍜',
      'description':
          'Savory stir-fried noodles tossed with crisp vegetables and flavorful Asian sauce.',
    },
    {
      'name': 'Sandwich',
      'category': 'Fast Food',
      'price': '3500 MMK',
      'icon': '🥪',
      'description':
          'Freshly toasted bread layered with savory fillings, greens, and light dressing.',
    },
    {
      'name': 'Ice Cream',
      'category': 'Dessert',
      'price': '2500 MMK',
      'icon': '🍦',
      'description':
          'Creamy and chilled sweet dessert perfect for cooling down anytime.',
    },
    {
      'name': 'Sushi',
      'category': 'Japanese Food',
      'price': '10000 MMK',
      'icon': '🍣',
      'description':
          'Vinegared rice rolls paired with fresh ingredients and traditional Japanese flavors.',
    },
    {
      'name': 'French Fries',
      'category': 'Fast Food',
      'price': '3000 MMK',
      'icon': '🍟',
      'description':
          'Crispy golden potato fries lightly salted and served hot.',
    },
    {
      'name': 'Chicken Salad',
      'category': 'Healthy Food',
      'price': '5500 MMK',
      'icon': '🥗',
      'description':
          'Tender chicken strips over mixed greens, cherry tomatoes, and light vinaigrette.',
    },
  ];

  get filteredFoods {
    final query = searchController.text.trim().toLowerCase();

    if (query.isNotEmpty) {
      return foods.where((food) {
        final name = (food['name'] ?? '').toLowerCase();
        final category = (food['category'] ?? '').toLowerCase();
        return name.contains(query) || category.contains(query);
      }).toList();
    }

    if (selectedCategory != null) {
      return foods
          .where((food) => food['category'] == selectedCategory)
          .toList();
    }

    return foods;
  }

  final pageTitles = [
    'Food Home',
    'Food Menu',
    'Contact Us',
    'About Us',
  ];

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
    });
  }

  void openFoodDetail(Map<String, String> food) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FoodDetailPage(food: food),
      ),
    );
  }

  Future<void> addToCartFirestore(Map<String, String> food) async {
    final cartRef = _cartCollection;
    if (cartRef == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please login first to add items to cart!'),
          duration: Duration(seconds: 1),
        ),
      );
      return;
    }

    final String name = food['name'] ?? '';
    final String category = food['category'] ?? '';
    final String priceText = food['price'] ?? '';
    final String icon = food['icon'] ?? '🍽️';
    final int unitPrice = _parseUnitPrice(priceText);

    try {
      await cartRef.add({
        'name': name,
        'category': category,
        'price': priceText,
        'unitPrice': unitPrice,
        'quantity': 1,
        'totalPrice': unitPrice,
        'icon': icon,
        'userId': _currentUser!.uid,
        'addedAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$name added to cart!'),
          duration: const Duration(seconds: 1),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to add to cart: $e'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _placeOrder(List docs) async {
    final user = _currentUser;
    final cartRef = _cartCollection;
    if (user == null || cartRef == null || docs.isEmpty) return;

    int totalAmount = 0;
    final orderItems = [];

    for (final doc in docs) {
      final item = doc.data() as Map<String, dynamic>;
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
      await _firestore.collection('orders').add({
        'userId': user.uid,
        'userEmail': user.email ?? '',
        'items': orderItems,
        'totalAmount': totalAmount,
        'status': 'Pending',
        'createdAt': FieldValue.serverTimestamp(),
      });

      final batch = _firestore.batch();
      for (final doc in docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Order placed! Total: $totalAmount MMK'),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to place order: $e'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _logout() async {
    await _auth.signOut();
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const LoginPage()),
    );
  }

  void _openCartSheet() {
    final cartRef = _cartCollection;
    if (cartRef == null) return;

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(16),
          child: StreamBuilder(
            stream: cartRef.orderBy('addedAt', descending: true).snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              final docs = snapshot.data?.docs ?? [];
              int totalAmount = 0;
              for (final doc in docs) {
                final item = doc.data() as Map<String, dynamic>;
                totalAmount += _getItemTotalPrice(item);
              }

              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Your Cart (Firestore)',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: docs.isEmpty
                        ? const Center(child: Text('Cart is empty!'))
                        : ListView.builder(
                            itemCount: docs.length,
                            itemBuilder: (context, index) {
                              final doc = docs[index];
                              final item = doc.data() as Map<String, dynamic>;
                              final int qty = (item['quantity'] as int?) ?? 1;
                              final int itemTotal = _getItemTotalPrice(item);
                              return ListTile(
                                leading: Text(
                                  item['icon'] ?? '🍽️',
                                  style: const TextStyle(fontSize: 28),
                                ),
                                title: Text(item['name'] ?? ''),
                                subtitle: Text('x$qty • $itemTotal MMK'),
                                trailing: IconButton(
                                  icon: const Icon(
                                    Icons.delete,
                                    color: Colors.red,
                                  ),
                                  onPressed: () => doc.reference.delete(),
                                ),
                              );
                            },
                          ),
                  ),
                  if (docs.isNotEmpty) ...[
                    const Divider(),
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
                        onPressed: () => _placeOrder(docs),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.deepOrange,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Place Order',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget buildFoodCard(Map<String, String> food) {
    return InkWell(
      borderRadius: BorderRadius.circular(15),
      onTap: () => openFoodDetail(food),
      child: Card(
        elevation: 3,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                food['icon'] ?? '🍽️',
                style: const TextStyle(fontSize: 50),
              ),
              const SizedBox(height: 8),
              Text(
                food['name'] ?? '',
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                food['category'] ?? '',
                style: const TextStyle(
                  color: Colors.grey,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                food['price'] ?? '',
                style: const TextStyle(
                  color: Colors.deepOrange,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () => addToCartFirestore(food),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.deepOrange,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Add to Cart'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget buildSearchResult(Map<String, String> food) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        leading: Text(
          food['icon'] ?? '🍽️',
          style: const TextStyle(fontSize: 35),
        ),
        title: Text(
          food['name'] ?? '',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        subtitle: Text(
          'Category: ${food['category'] ?? ''}',
          style: const TextStyle(color: Colors.black87),
        ),
        trailing: Text(
          food['price'] ?? '',
          style: const TextStyle(
            color: Colors.deepOrange,
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
        ),
        onTap: () => openFoodDetail(food),
      ),
    );
  }

  Widget buildCategories() {
    final categories = [
      {'icon': '🍔', 'name': 'Fast Food'},
      {'icon': '🍗', 'name': 'Chicken'},
      {'icon': '🍜', 'name': 'Asian Food'},
      {'icon': '🍦', 'name': 'Dessert'},
      {'icon': '🍣', 'name': 'Japanese Food'},
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: categories.map((category) {
          final name = category['name'] ?? '';
          final icon = category['icon'] ?? '🍽️';
          final isSelected = selectedCategory == name;

          return Padding(
            padding: const EdgeInsets.only(right: 12),
            child: InkWell(
              borderRadius: BorderRadius.circular(15),
              onTap: () => toggleCategory(name),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: isSelected ? Colors.deepOrange : Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: isSelected
                        ? Colors.deepOrange
                        : Colors.orange.shade200,
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      icon,
                      style: const TextStyle(fontSize: 30),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      name,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isSelected ? Colors.white : Colors.black87,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget buildFoodContent() {
    final isSearching = searchController.text.trim().isNotEmpty;
    final items = filteredFoods;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Delicious Food!',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          _currentUser?.email != null
              ? 'Logged in as ${_currentUser!.email}'
              : 'Order your favorite food here.',
          style: const TextStyle(
            color: Colors.grey,
            fontSize: 15,
          ),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: searchController,
          onChanged: (value) {
            setState(() {});
          },
          decoration: InputDecoration(
            hintText: 'Search food name...',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: isSearching
                ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      searchController.clear();
                      setState(() {});
                    },
                  )
                : null,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: const BorderSide(
                color: Colors.deepOrange,
                width: 2,
              ),
            ),
          ),
        ),
        const SizedBox(height: 25),
        if (isSearching) ...[
          const Text(
            'Search Results',
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 15),
          if (items.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(30),
                child: Text(
                  'No food found!',
                  style: TextStyle(
                    fontSize: 17,
                    color: Colors.grey,
                  ),
                ),
              ),
            )
          else ...[
            Text(
              '${items.length} food(s) found',
              style: const TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 12),
            ...items.map((food) => buildSearchResult(food)),
          ],
        ] else ...[
          if (selectedIndex == 0) ...[
            const Text(
              'Food Categories',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 15),
            buildCategories(),
            const SizedBox(height: 25),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                selectedCategory != null
                    ? '$selectedCategory (${items.length})'
                    : (selectedIndex == 0 ? 'Popular Foods' : 'Our Food Menu'),
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (selectedCategory != null)
                TextButton(
                  onPressed: () {
                    setState(() {
                      selectedCategory = null;
                    });
                  },
                  child: const Text(
                    'Show All',
                    style: TextStyle(color: Colors.deepOrange),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 15),
          if (items.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(30),
                child: Text(
                  'No items in this category yet.',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 0.68,
              ),
              itemBuilder: (context, index) {
                return buildFoodCard(items[index]);
              },
            ),
        ],
      ],
    );
  }

  Widget buildContactPage() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(25),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.contact_phone,
              size: 80,
              color: Colors.deepOrange,
            ),
            SizedBox(height: 20),
            Text(
              'Contact Us',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 20),
            ListTile(
              leading: Icon(Icons.phone, color: Colors.deepOrange),
              title: Text('Phone Number'),
              subtitle: Text('+95 9 123456789'),
            ),
            ListTile(
              leading: Icon(Icons.email, color: Colors.deepOrange),
              title: Text('Email'),
              subtitle: Text('foodshop@example.com'),
            ),
            ListTile(
              leading: Icon(Icons.location_on, color: Colors.deepOrange),
              title: Text('Address'),
              subtitle: Text('Yangon, Myanmar'),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildAboutPage() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(25),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.restaurant,
              size: 90,
              color: Colors.deepOrange,
            ),
            SizedBox(height: 20),
            Text(
              'About Our Food Shop',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 20),
            Text(
              'Welcome to our Food Ordering App! '
              'We provide delicious and fresh food '
              'for our customers. Our goal is to make '
              'food ordering easy and convenient.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                height: 1.6,
                color: Colors.grey,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cartRef = _cartCollection;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.restaurant, color: Colors.white),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                pageTitles[selectedIndex],
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        backgroundColor: Colors.deepOrange,
        foregroundColor: Colors.white,
        centerTitle: false,
        actions: [
          IconButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const OrdersPage()),
              );
            },
            tooltip: 'My Orders',
            icon: const Icon(Icons.receipt_long),
          ),
          if (cartRef != null)
            StreamBuilder(
              stream: cartRef.snapshots(),
              builder: (context, snapshot) {
                final count = snapshot.data?.docs.length ?? 0;
                return IconButton(
                  onPressed: _openCartSheet,
                  tooltip: 'Cart',
                  icon: Badge(
                    label: Text('$count'),
                    isLabelVisible: count > 0,
                    child: const Icon(Icons.shopping_cart),
                  ),
                );
              },
            ),
          IconButton(
            onPressed: _logout,
            tooltip: 'Logout',
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: selectedIndex == 0 || selectedIndex == 1
          ? buildFoodContent()
          : selectedIndex == 2
              ? buildContactPage()
              : buildAboutPage(),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: selectedIndex,
        onTap: onItemTapped,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: Colors.deepOrange,
        unselectedItemColor: Colors.grey,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.restaurant_menu),
            label: 'Menu',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.phone),
            label: 'Contact',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.info),
            label: 'About',
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }
}