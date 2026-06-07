import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';


class Product {
  final String id;
  final String title;
  final double price;
  final String imageUrl;
  int quantity;

  Product({
    required this.id,
    required this.title,
    required this.price,
    required this.imageUrl,
    this.quantity = 1,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: json['id']?.toString() ?? DateTime.now().millisecondsSinceEpoch.toString(),
      title: json['title'] ?? json['name'] ?? 'منتج بدون اسم',
      price: (json['price'] ?? 0).toDouble(),
      imageUrl: json['imageUrl'] ?? json['image'] ?? 'assets/images/placeholder.jpg',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'price': price,
      'imageUrl': imageUrl,
      'quantity': quantity,
    };
  }
  
  Product copyWith({int? quantity}) {
    return Product(
      id: id,
      title: title,
      price: price,
      imageUrl: imageUrl,
      quantity: quantity ?? this.quantity,
    );
  }
}


class UserProfile {
  String name;
  String email;
  String phone;
  
  UserProfile({
    required this.name, 
    required this.email, 
    required this.phone,
  });

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'email': email,
      'phone': phone,
    };
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      name: json['name'] ?? 'أية جميل',
      email: json['email'] ?? 'ayateea0@gmail.com',
      phone: json['phone'] ?? '7771.....',
    );
  }
}

class StoreProvider with ChangeNotifier {
  UserProfile _userProfile = UserProfile(
    name: 'أية جميل',
    email: 'ayateea0@gmail.com',
    phone: '7771.....',
  );

  UserProfile get userProfile => _userProfile;

  List<Product> _products = [];
  List<Product> _cart = [];
  bool _isLoading = false;
  bool _isOffline = false;
  String _errorMessage = '';

  List<Product> get products => _products;
  List<Product> get cart => _cart;
  bool get isLoading => _isLoading;
  bool get isOffline => _isOffline;
  String get errorMessage => _errorMessage;
  

  int get cartItemCount {
    return _cart.length;
  }
  
 
  double get cartTotal {
    double total = 0;
    for (var item in _cart) {
      total += item.price * item.quantity;
    }
    return total;
  }

  final List<Product> _localBackupProducts = [
    Product(id: '1', title: 'ساعة رجالي', price: 35.0, imageUrl: 'assets/images/clo7.jpg'),
    Product(id: '2', title: 'ساعة نسائي', price: 28.0, imageUrl: 'assets/images/aya.jpg'),
    Product(id: '3', title: 'خواتم مقترنين', price: 25.0, imageUrl: 'assets/images/cabb.jpg'),
    Product(id: '4', title: 'خواتم مميزة', price: 32.0, imageUrl: 'assets/images/cabll.jpg'),
    Product(id: '5', title: 'ورود حمراء', price: 31.0, imageUrl: 'assets/images/red.jpg'),
    Product(id: '6', title: 'باقة ورد', price: 42.0, imageUrl: 'assets/images/rose.jpg'),
    Product(id: '7', title: 'دبدوب لطيف', price: 12.0, imageUrl: 'assets/images/beer.jpg'),
    Product(id: '8', title: 'دبدوب وردي', price: 23.0, imageUrl: 'assets/images/pink.jpg'),
    Product(id: '9', title: 'عطر شانيل', price: 32.0, imageUrl: 'assets/images/chan.jpg'),
    Product(id: '10', title: 'عطر ليبر', price: 45.0, imageUrl: 'assets/images/libr.jpg'),
  ];

  Future<void> fetchProducts() async {
    _isLoading = true;
    _isOffline = false;
    _errorMessage = '';
    notifyListeners();

    final url = Uri.parse('https://api.mockapi.io/api/v1/products');
    final prefs = await SharedPreferences.getInstance();

    try {
      final response = await http
          .get(
            url,
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        List<dynamic> decodedData = json.decode(response.body);
        if (decodedData.isNotEmpty) {
          _products = decodedData.map((item) => Product.fromJson(item)).toList();
        } else {
          _products = _localBackupProducts;
        }
        
        final String encodedData = json.encode(_products.map((p) => p.toJson()).toList());
        await prefs.setString('cached_products', encodedData);
        _isOffline = false;
      } else {
        throw Exception();
      }
    } catch (_) {
      _isOffline = true;
      final String? cachedData = prefs.getString('cached_products');
      if (cachedData != null) {
        List<dynamic> decodedData = json.decode(cachedData);
        _products = decodedData.map((item) => Product.fromJson(item)).toList();
      } else {
        _products = _localBackupProducts;
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void addToCart(Product product) {
    int existingIndex = _cart.indexWhere((item) => item.id == product.id);
    
    if (existingIndex != -1) {
      _cart[existingIndex] = _cart[existingIndex].copyWith(
        quantity: _cart[existingIndex].quantity + 1,
      );
    } else {
      _cart.add(product.copyWith(quantity: 1));
    }
    
    notifyListeners();
    _saveCartToCache();
  }

  void increaseQuantity(String productId) {
    int index = _cart.indexWhere((item) => item.id == productId);
    if (index != -1) {
      _cart[index] = _cart[index].copyWith(
        quantity: _cart[index].quantity + 1,
      );
      notifyListeners();
      _saveCartToCache();
    }
  }

  void decreaseQuantity(String productId) {
    int index = _cart.indexWhere((item) => item.id == productId);
    if (index != -1) {
      if (_cart[index].quantity > 1) {
        _cart[index] = _cart[index].copyWith(
          quantity: _cart[index].quantity - 1,
        );
      } else {
        _cart.removeAt(index);
      }
      notifyListeners();
      _saveCartToCache();
    }
  }

  void removeFromCart(String id) {
    _cart.removeWhere((p) => p.id == id);
    notifyListeners();
    _saveCartToCache();
  }


  Future<void> checkout(BuildContext context) async {
    if (_cart.isEmpty) return;
    
  
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('✅ تم الدفع بنجاح! شكراً لتسوقك معنا 🎉', textAlign: TextAlign.center),
        backgroundColor: Colors.green,
        duration: Duration(seconds: 2),
      ),
    );
    

    await Future.delayed(const Duration(seconds: 2));
    
   
    _cart.clear();
    notifyListeners();
    _saveCartToCache();
    
    
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('🛒 تم إفراغ السلة بنجاح', textAlign: TextAlign.center),
        backgroundColor: Colors.purple,
        duration: Duration(seconds: 1),
      ),
    );
  }

  Future<void> _saveCartToCache() async {
    final prefs = await SharedPreferences.getInstance();
    final cartData = json.encode(_cart.map((p) => p.toJson()).toList());
    await prefs.setString('saved_cart', cartData);
  }

  Future<void> loadSavedCart() async {
    final prefs = await SharedPreferences.getInstance();
    final String? savedCart = prefs.getString('saved_cart');
    if (savedCart != null) {
      List<dynamic> decodedData = json.decode(savedCart);
      _cart.clear();
      _cart.addAll(decodedData.map((item) => Product.fromJson(item)).toList());
      notifyListeners();
    }
  }

  void updateProfile(String newName, String newEmail, String newPhone) async {
    _userProfile.name = newName;
    _userProfile.email = newEmail;
    _userProfile.phone = newPhone;
    notifyListeners();
    
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_profile', json.encode(_userProfile.toJson()));
  }

  Future<void> loadUserProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final String? savedProfile = prefs.getString('user_profile');
    if (savedProfile != null) {
      _userProfile = UserProfile.fromJson(json.decode(savedProfile));
      notifyListeners();
    }
  }

  Future<void> retryFetch() async {
    await fetchProducts();
  }
}

// ==================== مزود المفضلة ====================
class FavoritesProvider with ChangeNotifier {
  List<String> _favoriteProductIds = [];
  List<String> get favoriteProductIds => _favoriteProductIds;

  FavoritesProvider() {
    _loadFavoritesFromDevice();
  }

  void toggleFavorite(String productId) async {
    if (_favoriteProductIds.contains(productId)) {
      _favoriteProductIds.remove(productId);
    } else {
      _favoriteProductIds.add(productId);
    }
    notifyListeners();
    
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_favorites', json.encode(_favoriteProductIds));
  }

  bool isFavorite(String productId) {
    return _favoriteProductIds.contains(productId);
  }

  Future<void> _loadFavoritesFromDevice() async {
    final prefs = await SharedPreferences.getInstance();
    final String? savedFavs = prefs.getString('user_favorites');
    if (savedFavs != null) {
      final List<dynamic> decoded = json.decode(savedFavs);
      _favoriteProductIds = decoded.cast<String>();
      notifyListeners();
    }
  }
}

// ==================== التطبيق الرئيسي ====================
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  final storeProvider = StoreProvider();
  await storeProvider.loadUserProfile();
  await storeProvider.loadSavedCart();
  
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (context) => storeProvider..fetchProducts()),
        ChangeNotifierProvider(create: (context) => FavoritesProvider()),
      ],
      child: const PurpleStoreApp(),
    ),
  );
}

class PurpleStoreApp extends StatelessWidget {
  const PurpleStoreApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'متجر الهدايا',
      theme: ThemeData(
        primarySwatch: Colors.purple,
        scaffoldBackgroundColor: const Color(0xFFFBF7FF),
        useMaterial3: true,
      ),
      home: const MainNavigation(),
    );
  }
}

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  _MainNavigationState createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _index = 0;
  
  final List<Widget> _screens = const [
    HomeScreen(),
    FavoritesScreen(),
    CartScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final cartCount = Provider.of<StoreProvider>(context).cartItemCount;

    return Scaffold(
      body: _screens[_index],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _index,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: Colors.purple,
        unselectedItemColor: Colors.grey,
        onTap: (i) {
          setState(() {
            _index = i;
          });
        },
        items: [
          const BottomNavigationBarItem(icon: Icon(Icons.home), label: "الرئيسية"),
          const BottomNavigationBarItem(icon: Icon(Icons.favorite), label: "المفضلة"),
          BottomNavigationBarItem(
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.shopping_cart),
                if (cartCount > 0)
                  Positioned(
                    right: -8,
                    top: -8,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 20,
                        minHeight: 20,
                      ),
                      child: Text(
                        '$cartCount',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            ),
            label: "السلة",
          ),
          const BottomNavigationBarItem(icon: Icon(Icons.person), label: "حسابي"),
        ],
      ),
    );
  }
}

// ==================== شاشة الرئيسية ====================
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = Provider.of<StoreProvider>(context);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text("kindness- sections", style: TextStyle(color: Colors.white)), 
        centerTitle: true, 
        backgroundColor: const Color.fromARGB(255, 217, 141, 231),
        actions: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              IconButton(
                icon: const Icon(Icons.shopping_cart, color: Colors.white),
                onPressed: () {
                  final navigationState = context.findAncestorStateOfType<_MainNavigationState>();
                  if (navigationState != null) {
                    navigationState.setState(() {
                      navigationState._index = 2;
                    });
                  }
                },
              ),
              if (store.cartItemCount > 0)
                Positioned(
                  right: 4,
                  top: 4,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: Colors.red,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 16,
                      minHeight: 16,
                    ),
                    child: Text(
                      '${store.cartItemCount}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
      body: store.isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.purple))
          : store.products.isEmpty
              ? const Center(child: Text("لا توجد منتجات حالياً"))
              : GridView.builder(
                  padding: const EdgeInsets.all(10),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2, 
                    childAspectRatio: 0.75, 
                    crossAxisSpacing: 10, 
                    mainAxisSpacing: 10
                  ),
                  itemCount: store.products.length,
                  itemBuilder: (ctx, i) => ProductCard(product: store.products[i]),
                ),
    );
  }
}

class ProductCard extends StatelessWidget {
  final Product product;
  const ProductCard({super.key, required this.product});

  @override
  Widget build(BuildContext context) {
    final store = Provider.of<StoreProvider>(context, listen: false);
    final favProvider = Provider.of<FavoritesProvider>(context);
    final isFav = favProvider.isFavorite(product.id);

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(15)), 
              child: Image.asset(
                product.imageUrl, 
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    color: Colors.grey[200],
                    child: const Icon(Icons.image_not_supported, size: 50),
                  );
                },
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.title, 
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14), 
                  maxLines: 1,
                ),
                const SizedBox(height: 4),
                Text(
                  "${product.price} \$", 
                  style: const TextStyle(color: Colors.purple, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              IconButton(
                icon: Icon(isFav ? Icons.favorite : Icons.favorite_border, color: Colors.red),
                onPressed: () => favProvider.toggleFavorite(product.id),
                tooltip: isFav ? 'إزالة من المفضلة' : 'إضافة إلى المفضلة',
              ),
              IconButton(
                icon: const Icon(Icons.add_shopping_cart, color: Colors.purple),
                onPressed: () {
                  store.addToCart(product);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('✅ تم إضافة ${product.title} إلى السلة', textAlign: TextAlign.center),
                      backgroundColor: Colors.green,
                      duration: const Duration(seconds: 1),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                },
                tooltip: 'إضافة إلى السلة',
              ),
            ],
          )
        ],
      ),
    );
  }
}

// ==================== شاشة السلة ====================
class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = Provider.of<StoreProvider>(context);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text("سلة المشتريات", style: TextStyle(color: Colors.white)), 
        backgroundColor: Colors.purple,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                '${store.cartItemCount} منتج',
                style: const TextStyle(color: Colors.white, fontSize: 14),
              ),
            ),
          ),
        ],
      ),
      body: store.cart.isEmpty
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.shopping_cart_outlined, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text("سلتك فارغة"),
                  SizedBox(height: 8),
                  Text("أضف منتجات إلى السلة"),
                ],
              ),
            )
          : Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    itemCount: store.cart.length,
                    itemBuilder: (ctx, i) {
                      final product = store.cart[i];
                      return Card(
                        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.asset(
                                  product.imageUrl, 
                                  width: 60, 
                                  height: 60, 
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) {
                                    return Container(
                                      width: 60,
                                      height: 60,
                                      color: Colors.grey[200],
                                      child: const Icon(Icons.image_not_supported),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      product.title,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      "${product.price} \$",
                                      style: const TextStyle(
                                        color: Colors.purple,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                children: [
                                  Row(
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.remove_circle_outline, color: Colors.purple),
                                        onPressed: () => store.decreaseQuantity(product.id),
                                        iconSize: 28,
                                      ),
                                      Container(
                                        width: 40,
                                        alignment: Alignment.center,
                                        child: Text(
                                          '${product.quantity}',
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.add_circle_outline, color: Colors.purple),
                                        onPressed: () => store.increaseQuantity(product.id),
                                        iconSize: 28,
                                      ),
                                    ],
                                  ),
                                  Text(
                                    '${(product.price * product.quantity).toStringAsFixed(2)} \$',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey,
                                    ),
                                  ),
                                ],
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline, color: Colors.red),
                                onPressed: () => store.removeFromCart(product.id),
                                tooltip: 'حذف من السلة',
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.grey.withOpacity(0.3),
                        spreadRadius: 1,
                        blurRadius: 5,
                        offset: const Offset(0, -3),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'عدد المنتجات:',
                            style: TextStyle(fontSize: 16),
                          ),
                          Text(
                            '${store.cartItemCount}',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'المجموع الكلي:',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            '${store.cartTotal.toStringAsFixed(2)} \$',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.purple,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.purple,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          onPressed: store.cart.isEmpty
                              ? null
                              : () => store.checkout(context),
                          child: const Text(
                            'إتمام الشراء',
                            style: TextStyle(color: Colors.white, fontSize: 16),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

// ==================== شاشة المفضلة ====================
class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = Provider.of<StoreProvider>(context);
    final favProvider = Provider.of<FavoritesProvider>(context);
    final favProducts = store.products.where((p) => favProvider.isFavorite(p.id)).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text("المفضلة", style: TextStyle(color: Colors.white)), 
        backgroundColor: Colors.purple,
      ),
      body: favProducts.isEmpty
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.favorite_border, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text("لا توجد منتجات في المفضلة"),
                ],
              ),
            )
          : ListView.builder(
              itemCount: favProducts.length,
              itemBuilder: (ctx, i) => Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: ListTile(
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.asset(
                      favProducts[i].imageUrl, 
                      width: 50, 
                      height: 50, 
                      fit: BoxFit.cover,
                    ),
                  ),
                  title: Text(favProducts[i].title),
                  subtitle: Text("${favProducts[i].price} \$"),
                  trailing: IconButton(
                    icon: const Icon(Icons.favorite, color: Colors.red),
                    onPressed: () => favProvider.toggleFavorite(favProducts[i].id),
                    tooltip: 'إزالة من المفضلة',
                  ),
                ),
              ),
            ),
    );
  }
}


class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  _ProfileScreenState createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = Provider.of<StoreProvider>(context);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text("حسابي", style: TextStyle(color: Colors.white)), 
        backgroundColor: Colors.purple,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: CircleAvatar(
                radius: 50,
                backgroundColor: Colors.purple[100],
                child: const Icon(Icons.person, size: 50, color: Colors.purple),
              ),
            ),
            const SizedBox(height: 30),
            _buildInfoCard(
              icon: Icons.person,
              label: 'الاسم',
              value: store.userProfile.name,
            ),
            const SizedBox(height: 16),
            _buildInfoCard(
              icon: Icons.email,
              label: 'البريد الإلكتروني',
              value: store.userProfile.email,
            ),
            const SizedBox(height: 16),
            _buildInfoCard(
              icon: Icons.phone,
              label: 'رقم الهاتف',
              value: store.userProfile.phone,
            ),
            const SizedBox(height: 30),
            Center(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.purple,
                  padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 12),
                ),
                onPressed: () => _showEditDialog(context, store),
                icon: const Icon(Icons.edit, color: Colors.white),
                label: const Text("تعديل البيانات", style: TextStyle(color: Colors.white, fontSize: 16)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard({required IconData icon, required String label, required String value}) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            Icon(icon, color: Colors.purple, size: 28),
            const SizedBox(width: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                const SizedBox(height: 4),
                Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showEditDialog(BuildContext context, StoreProvider store) {
    _nameController.text = store.userProfile.name;
    _emailController.text = store.userProfile.email;
    _phoneController.text = store.userProfile.phone;
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تعديل بيانات الحساب', textAlign: TextAlign.center, style: TextStyle(color: Colors.purple)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameController, 
              decoration: const InputDecoration(
                labelText: 'الاسم',
                prefixIcon: Icon(Icons.person),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _emailController, 
              decoration: const InputDecoration(
                labelText: 'البريد الإلكتروني',
                prefixIcon: Icon(Icons.email),
              ),
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _phoneController, 
              decoration: const InputDecoration(
                labelText: 'رقم الهاتف',
                prefixIcon: Icon(Icons.phone),
              ),
              keyboardType: TextInputType.phone,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () {
              store.updateProfile(_nameController.text, _emailController.text, _phoneController.text);
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('✅ تم تحديث حسابك بنجاح!', textAlign: TextAlign.center), 
                  backgroundColor: Colors.purple,
                  duration: Duration(seconds: 2),
                ),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.purple),
            child: const Text('حفظ', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}