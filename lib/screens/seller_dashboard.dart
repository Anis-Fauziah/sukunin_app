import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../providers/auth_provider.dart';
import '../providers/product_provider.dart';
import '../models/product.dart';
import '../models/order.dart';
import '../services/api_service.dart';
import '../services/fcm_service.dart';
import '../utils/constants.dart';
import 'edit_product_screen.dart';

class SellerDashboard extends StatefulWidget {
  const SellerDashboard({super.key});

  @override
  State<SellerDashboard> createState() => _SellerDashboardState();
}

class _SellerDashboardState extends State<SellerDashboard> {
  List<Order> _orders = [];
  bool _isStatsLoading = false;
  bool _isDeleting = false;
  int _currentIndex = 0;
  WebSocketChannel? _wsChannel;

  List<List<Order>> get _groupedOrdersList {
    final List<List<Order>> groups = [];
    final Set<String> keys = {};
    
    for (var order in _orders) {
      final String key = (order.transactionId != null && order.transactionId!.isNotEmpty)
          ? order.transactionId!
          : 'SINGLE_${order.id}';
      
      if (!keys.contains(key)) {
        keys.add(key);
        groups.add([order]);
      } else {
        final idx = groups.indexWhere((g) {
          final first = g.first;
          final gKey = (first.transactionId != null && first.transactionId!.isNotEmpty)
              ? first.transactionId!
              : 'SINGLE_${first.id}';
          return gKey == key;
        });
        if (idx != -1) {
          groups[idx].add(order);
        }
      }
    }
    return groups;
  }

  // Notification form state
  final _notifTitleController = TextEditingController();
  final _notifBodyController = TextEditingController();
  String _selectedNotifType = 'promo';
  int? _selectedBuyerId; // null means broadcast
  bool _isSendingNotif = false;
  bool _showNotificationForm = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAuthAndFetch();
    });
    _connectWebSocket();
    _fetchStats();
  }

  @override
  void dispose() {
    _wsChannel?.sink.close();
    _notifTitleController.dispose();
    _notifBodyController.dispose();
    super.dispose();
  }

  // Ensures route protection and data fetching
  void _checkAuthAndFetch() {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    if (!authProvider.isAuthenticated) {
      Navigator.pushReplacementNamed(context, '/login');
      return;
    }
    if (authProvider.role != 'seller') {
      Navigator.pushReplacementNamed(context, '/home');
      return;
    }

    Provider.of<ProductProvider>(context, listen: false).fetchProducts().catchError((e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mengambil data produk: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    });
  }

  // Connects to backup WebSocket server for real-time notifications
  void _connectWebSocket() {
    try {
      _wsChannel = WebSocketChannel.connect(Uri.parse(Constants.wsUrl));
      _wsChannel!.stream.listen((message) {
        debugPrint('WS Seller: Message received: $message');
        final Map<String, dynamic> data = jsonDecode(message);
        if (data['event'] == 'NEW_ORDER') {
          _fetchStats(); // Reload orders and stats
          
          final order = data['order'];
          final int orderId = (order != null && order['id'] != null) ? order['id'] : DateTime.now().millisecondsSinceEpoch.hashCode;
          final productName = (order != null && order['product_name'] != null) ? order['product_name'] : 'Kripik Sukun';
          final qty = (order != null && order['quantity'] != null) ? order['quantity'] : 1;

          FcmService.showLocalNotification(
            orderId,
            'Pesanan Baru Masuk!',
            'Real-time: Pesanan kripik sukun $productName ($qty pcs) baru saja masuk.',
            message.toString(),
          );

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Real-time: Pesanan baru telah masuk!'),
                backgroundColor: Colors.blue,
              ),
            );
          }
        }
      }, onError: (err) {
        debugPrint('WS Seller: Error occurred: $err');
      }, onDone: () {
        debugPrint('WS Seller: Connection closed');
      });
    } catch (e) {
      debugPrint('WS Seller: Connection failed: $e');
    }
  }

  // Fetch real orders to calculate metrics
  Future<void> _fetchStats() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    if (authProvider.user == null) return;
    setState(() => _isStatsLoading = true);
    try {
      final orders = await ApiService.getOrders(
        authProvider.token!,
        authProvider.role,
        authProvider.user!.id,
      );
      setState(() {
        _orders = orders;
      });
    } catch (e) {
      debugPrint('Seller stats fetch error: $e');
    } finally {
      if (mounted) {
        setState(() => _isStatsLoading = false);
      }
    }
  }

  // Handle product deletion
  Future<void> _deleteProduct(int id) async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final productProvider = Provider.of<ProductProvider>(context, listen: false);
    setState(() => _isDeleting = true);
    try {
      await productProvider.deleteProduct(authProvider.token!, id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Produk berhasil dihapus'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menghapus produk: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isDeleting = false);
      }
    }
  }

  void _showDeleteConfirmDialog(Product product) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Text('Hapus Produk'),
        content: Text('Apakah Anda yakin ingin menghapus ${product.name}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _deleteProduct(product.id);
            },
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showDeleteVariantConfirmDialog(dynamic variant) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Text('Hapus Varian'),
        content: Text('Apakah Anda yakin ingin menghapus varian ${variant.sizeName}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _deleteVariant(variant.id);
            },
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteVariant(int variantId) async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final productProvider = Provider.of<ProductProvider>(context, listen: false);
    setState(() => _isDeleting = true);
    try {
      await productProvider.deleteVariant(authProvider.token!, variantId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Varian berhasil dihapus'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menghapus varian: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isDeleting = false);
      }
    }
  }

  // Updates order status on the backend (triggers FCM to buyer)
  Future<void> _updateOrderStatus(int orderId, String status) async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    try {
      await ApiService.updateOrderStatus(
        authProvider.token!,
        orderId,
        status,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Status pesanan berhasil diubah ke: $status'),
            backgroundColor: Colors.green,
          ),
        );
      }
      await _fetchStats(); // Refresh order list
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mengubah status: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // Sends notification to buyer(s)
  Future<void> _sendNotification() async {
    if (_notifTitleController.text.trim().isEmpty || _notifBodyController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Judul dan isi notifikasi wajib diisi!'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isSendingNotif = true);
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    try {
      await ApiService.sendNotification(
        authProvider.token!,
        _selectedBuyerId,
        _notifTitleController.text.trim(),
        _notifBodyController.text.trim(),
        _selectedNotifType,
      );
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Notifikasi berhasil dikirim!'),
            backgroundColor: Colors.green,
          ),
        );
        _notifTitleController.clear();
        _notifBodyController.clear();
        setState(() {
          _selectedBuyerId = null;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mengirim notifikasi: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSendingNotif = false);
      }
    }
  }

  // Handle logout action
  Future<void> _logout() async {
    try {
      await Provider.of<AuthProvider>(context, listen: false).logout();
      if (mounted) {
        Navigator.pushReplacementNamed(context, '/login');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Logout gagal: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  String _formatPrice(int price) {
    final str = price.toString();
    final buffer = StringBuffer();
    int count = 0;
    for (int i = str.length - 1; i >= 0; i--) {
      buffer.write(str[i]);
      count++;
      if (count % 3 == 0 && i != 0) {
        buffer.write('.');
      }
    }
    return buffer.toString().split('').reversed.join('');
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null) return '-';
    final parsed = DateTime.tryParse(dateStr);
    if (parsed == null) return dateStr.length > 10 ? dateStr.substring(0, 10) : dateStr;
    
    final months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agt', 'Sep', 'Okt', 'Nov', 'Des'
    ];
    return '${parsed.day.toString().padLeft(2, '0')} ${months[parsed.month - 1]} ${parsed.year}';
  }

  Widget _buildStatCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String value,
    required String subtitle,
    required Color subtitleColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(8),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconColor.withAlpha(25),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.grey,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 9,
                    color: subtitleColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color bgColor;
    Color textColor;
    String label;

    switch (status.toLowerCase()) {
      case 'pending':
        bgColor = Constants.accentColor.withAlpha(25);
        textColor = Constants.accentColor;
        label = 'Menunggu';
        break;
      case 'diproses':
        bgColor = Colors.amber.shade700.withAlpha(25);
        textColor = Colors.amber.shade900;
        label = 'Diproses';
        break;
      case 'dikirim':
        bgColor = Colors.blue.withAlpha(25);
        textColor = Colors.blue;
        label = 'Dikirim';
        break;
      case 'selesai':
        bgColor = Constants.primaryColor.withAlpha(25);
        textColor = Constants.primaryColor;
        label = 'Selesai';
        break;
      default:
        bgColor = Colors.grey.withAlpha(25);
        textColor = Colors.grey;
        label = status.toUpperCase();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: textColor,
          fontWeight: FontWeight.bold,
          fontSize: 10,
        ),
      ),
    );
  }

  Widget _buildProductItem(Product product) {
    final totalStock = product.variants.fold<int>(0, (sum, v) => sum + v.stock);
    final minPrice = product.minPrice;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 6.0),
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200, width: 1.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(4),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Main Product Row
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 65,
                  height: 65,
                  child: Constants.buildProductImage(
                    product.imageUrl,
                    fit: BoxFit.cover,
                    fallback: _buildProductPlaceholder(),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Constants.textDark,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Total Stok: $totalStock pcs • ${product.category.toUpperCase()}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Constants.primaryColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Mulai Rp ${_formatPrice(minPrice)}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: Colors.orange,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => EditProductScreen(product: product),
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Constants.primaryColor.withAlpha(100)),
                      ),
                      child: const Icon(
                        Icons.edit_outlined,
                        size: 18,
                        color: Constants.primaryColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () {
                      _showDeleteConfirmDialog(product);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: const Icon(
                        Icons.delete_outline,
                        size: 18,
                        color: Colors.red,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          
          // Variants Section
          const SizedBox(height: 12),
          const Divider(height: 1, thickness: 0.5),
          const SizedBox(height: 12),
          
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Varian Ukuran / Harga',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Constants.textDark,
                ),
              ),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pushNamed(context, '/add-variant', arguments: product);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Constants.primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  minimumSize: Size.zero,
                  elevation: 0,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                icon: const Icon(Icons.add, size: 14),
                label: const Text(
                  'TAMBAH',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          
          if (product.variants.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12.0),
              child: Text(
                'Belum ada varian. Klik TAMBAH untuk mendefinisikan varian ukuran, harga, dan stok.',
                style: TextStyle(fontSize: 11, color: Colors.grey, fontStyle: FontStyle.italic),
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: product.variants.length,
              itemBuilder: (context, vIndex) {
                final variant = product.variants[vIndex];
                return Container(
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey.shade200, width: 0.5),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              variant.sizeName,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: Constants.textDark,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Text(
                                  'Rp ${_formatPrice(variant.price)}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.orange,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '•  Stok: ${variant.stock}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: variant.stock <= 0 ? Colors.red : Colors.grey.shade700,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                if (variant.weightGram != null) ...[
                                  const SizedBox(width: 8),
                                  Text(
                                    '•  ${variant.weightGram}g',
                                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                                  ),
                                ],
                              ],
                            ),
                            if (variant.sku != null && variant.sku!.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                'SKU: ${variant.sku}',
                                style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () {
                              Navigator.pushNamed(
                                context,
                                '/edit-variant',
                                arguments: {
                                  'product': product,
                                  'variant': variant,
                                },
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: Colors.grey.shade300),
                              ),
                              child: const Icon(
                                Icons.settings_outlined,
                                size: 14,
                                color: Colors.grey,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: () {
                              _showDeleteVariantConfirmDialog(variant);
                            },
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: Colors.red.shade200),
                              ),
                              child: const Icon(
                                Icons.delete_outline,
                                size: 14,
                                color: Colors.red,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildProductPlaceholder() {
    return Container(
      color: Colors.grey.shade100,
      padding: const EdgeInsets.all(8),
      child: Image.asset(
        'assets/images/logo.png',
        fit: BoxFit.contain,
      ),
    );
  }

  // TAB 0: Dashboard Tab
  Widget _buildDashboardTab(AuthProvider authProvider, ProductProvider productProvider, List<Product> sellerProducts, int totalRevenue, int uniqueBuyersCount) {
    final recentGroupedOrders = _groupedOrdersList.take(3).toList();

    return RefreshIndicator(
      onRefresh: () async {
        await productProvider.fetchProducts();
        await _fetchStats();
      },
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          children: [
            // Green curved header container
            Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: Constants.primaryColor,
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(32),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(24.0, 12.0, 24.0, 24.0),
              child: SafeArea(
                bottom: false,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text(
                            'Sukunin',
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            'Seller Dashboard',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.green.shade100,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            'Halo, ${authProvider.user?.name ?? 'Seller'}',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const Text(
                            'Berikut adalah kinerja toko Anda hari ini.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 70,
                      height: 70,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withAlpha(20),
                            blurRadius: 6,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: ClipOval(
                        child: Padding(
                          padding: const EdgeInsets.all(6.0),
                          child: Image.asset(
                            'assets/images/logo.png',
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Statistics cards
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _buildStatCard(
                          icon: Icons.shopping_bag_outlined,
                          iconColor: Colors.green.shade700,
                          title: "Pesanan Masuk",
                          value: "${_orders.length}",
                          subtitle: "Total pesanan pembeli",
                          subtitleColor: Colors.green.shade700,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildStatCard(
                          icon: Icons.account_balance_wallet_outlined,
                          iconColor: Colors.green.shade700,
                          title: "Omset Penjualan",
                          value: 'Rp${_formatPrice(totalRevenue)}',
                          subtitle: "Dari total transaksi",
                          subtitleColor: Colors.green.shade700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildStatCard(
                          icon: Icons.inventory_2_outlined,
                          iconColor: Colors.green.shade700,
                          title: "Total Produk",
                          value: "${sellerProducts.length}",
                          subtitle: "Produk aktif di katalog",
                          subtitleColor: Colors.grey,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildStatCard(
                          icon: Icons.people_outline,
                          iconColor: Colors.green.shade700,
                          title: "Pelanggan Unik",
                          value: "$uniqueBuyersCount",
                          subtitle: "Membeli produk Anda",
                          subtitleColor: Colors.green.shade700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Recent Orders Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Pesanan Terbaru',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Constants.primaryColor,
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _currentIndex = 1; // switch to orders tab
                      });
                    },
                    child: const Text(
                      'Lihat Semua',
                      style: TextStyle(
                        fontSize: 13,
                        color: Constants.primaryColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Recent Orders List
            if (_isStatsLoading && _orders.isEmpty)
              const Center(child: CircularProgressIndicator())
            else if (_orders.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24.0),
                child: Text('Belum ada pesanan terbaru.', style: TextStyle(color: Colors.grey)),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                itemCount: recentGroupedOrders.length,
                itemBuilder: (context, index) {
                  final groupOrders = recentGroupedOrders[index];
                  final primaryOrder = groupOrders.first;
                  
                  final int productSubtotal = groupOrders.fold<int>(
                    0,
                    (sum, item) => sum + ((item.price ?? 15000) * item.quantity),
                  );
                  final int grandTotal = primaryOrder.grandTotal ?? 
                      (productSubtotal + (primaryOrder.deliveryFee ?? 0));

                  return GestureDetector(
                    onTap: () {
                      Navigator.pushNamed(context, '/order-detail', arguments: groupOrders).then((_) {
                        _fetchStats(); // refresh data on return
                      });
                    },
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade100),
                      ),
                      child: Row(
                        children: [
                          _buildStatusBadge(primaryOrder.status),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  groupOrders.map((o) => o.productName ?? 'Produk').join(', '),
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${groupOrders.fold<int>(0, (sum, o) => sum + o.quantity)} pcs • Pembeli: ${primaryOrder.buyerName}',
                                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            'Rp${_formatPrice(grandTotal)}',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.orange),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  // TAB 1: Orders Management Tab
  Widget _buildOrdersTab(ProductProvider productProvider) {
    return Scaffold(
      backgroundColor: Constants.backgroundColor,
      appBar: AppBar(
        backgroundColor: Constants.backgroundColor,
        elevation: 0,
        centerTitle: false,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Manajemen Pesanan',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Constants.primaryColor,
              ),
            ),
            Text(
              '${_orders.length} Pesanan Masuk (Real-time)',
              style: const TextStyle(
                fontSize: 12,
                color: Colors.grey,
              ),
            ),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _fetchStats,
        child: _orders.isEmpty
            ? const Center(
                child: SingleChildScrollView(
                  physics: AlwaysScrollableScrollPhysics(),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.shopping_bag_outlined, size: 60, color: Colors.grey),
                      SizedBox(height: 12),
                      Text(
                        'Belum ada pesanan masuk.',
                        style: TextStyle(fontSize: 15, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                itemCount: _groupedOrdersList.length,
                itemBuilder: (context, index) {
                  final groupOrders = _groupedOrdersList[index];
                  final primaryOrder = groupOrders.first;
                  final List<String> statuses = ['pending', 'diproses', 'dikirim', 'selesai'];

                  return GestureDetector(
                    onTap: () {
                      Navigator.pushNamed(context, '/order-detail', arguments: groupOrders).then((_) {
                        _fetchStats(); // refresh data on return
                      });
                    },
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 14.0),
                      padding: const EdgeInsets.all(16.0),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey.shade100, width: 1.0),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withAlpha(5),
                            blurRadius: 6,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                primaryOrder.transactionId != null && primaryOrder.transactionId!.isNotEmpty
                                    ? 'Transaksi #${primaryOrder.transactionId}'
                                    : 'Pesanan #${primaryOrder.id}',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Constants.textDark),
                              ),
                              _buildStatusBadge(primaryOrder.status),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _formatDate(primaryOrder.createdAt),
                            style: const TextStyle(fontSize: 10, color: Colors.grey),
                          ),
                          const Divider(height: 20),
                          // List all product details
                          ...groupOrders.map((order) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  order.productName ?? 'Produk Sukunin',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Constants.textDark),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Varian: ${order.variantSize ?? "-"} • ${order.quantity} pcs',
                                      style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                                    ),
                                    Text(
                                      'Rp${_formatPrice(order.quantity * (order.price ?? 0))}',
                                      style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.orange, fontSize: 12),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                              ],
                            );
                          }),
                          const Divider(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Grand Total:',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey.shade700),
                              ),
                              Text(
                                'Rp${_formatPrice(primaryOrder.grandTotal ?? groupOrders.fold<int>(0, (sum, o) => sum + (o.quantity * (o.price ?? 0))) + (primaryOrder.deliveryFee ?? 0))}',
                                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.orange, fontSize: 14),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              const Icon(Icons.person_outline, size: 13, color: Colors.grey),
                              const SizedBox(width: 4),
                              Text(
                                'Pembeli: ${primaryOrder.buyerName ?? 'Pembeli'}',
                                style: const TextStyle(fontSize: 12, color: Colors.black87),
                              ),
                            ],
                          ),
                          const Divider(height: 24),
                          const Text(
                            'Perbarui Status:',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.grey),
                          ),
                          const SizedBox(height: 8),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: statuses.map((status) {
                                final isCurrent = primaryOrder.status == status;
                                String label;
                                switch (status) {
                                  case 'pending':
                                    label = 'Menunggu';
                                    break;
                                  case 'diproses':
                                    label = 'Proses';
                                    break;
                                  case 'dikirim':
                                    label = 'Kirim';
                                    break;
                                  case 'selesai':
                                    label = 'Selesai';
                                    break;
                                  default:
                                    label = status;
                                }

                                return Container(
                                  margin: const EdgeInsets.only(right: 6.0),
                                  child: ElevatedButton(
                                    onPressed: isCurrent ? null : () => _updateOrderStatus(primaryOrder.id, status),
                                    style: ElevatedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      backgroundColor: isCurrent ? Colors.grey.shade300 : Constants.primaryColor,
                                      foregroundColor: isCurrent ? Colors.grey.shade600 : Colors.white,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    child: Text(
                                      label,
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }

  // TAB 2: Products Catalog Tab
  Widget _buildProductsTab(List<Product> sellerProducts, ProductProvider productProvider) {
    return Scaffold(
      backgroundColor: Constants.backgroundColor,
      appBar: AppBar(
        backgroundColor: Constants.backgroundColor,
        elevation: 0,
        centerTitle: false,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Katalog Produk Saya',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Constants.primaryColor,
              ),
            ),
            Text(
              '${sellerProducts.length} Produk Aktif',
              style: const TextStyle(
                fontSize: 12,
                color: Colors.grey,
              ),
            ),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () => productProvider.fetchProducts(),
        child: sellerProducts.isEmpty
            ? const Center(
                child: SingleChildScrollView(
                  physics: AlwaysScrollableScrollPhysics(),
                  child: Padding(
                    padding: EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.inventory_2_outlined, size: 60, color: Colors.grey),
                        SizedBox(height: 12),
                        Text(
                          'Anda belum mengunggah produk.',
                          style: TextStyle(fontSize: 15, color: Colors.grey),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Tekan tombol + di sudut kanan bawah untuk mengunggah produk baru.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.only(top: 8.0, bottom: 80.0),
                itemCount: sellerProducts.length,
                itemBuilder: (context, index) {
                  return _buildProductItem(sellerProducts[index]);
                },
              ),
      ),
    );
  }

  // TAB 3: Notifications & Customers Tab
  Widget _buildNotificationsTab(ProductProvider productProvider) {
    // Extract unique buyers list
    final Map<int, Map<String, dynamic>> customerMap = {};
    for (var order in _orders) {
      if (order.buyerId != 0) {
        final buyerId = order.buyerId;
        if (!customerMap.containsKey(buyerId)) {
          customerMap[buyerId] = {
            'id': buyerId,
            'name': order.buyerName ?? 'Pembeli #$buyerId',
            'orderCount': 0,
          };
        }
        customerMap[buyerId]!['orderCount'] = customerMap[buyerId]!['orderCount'] + 1;
      }
    }
    final List<Map<String, dynamic>> customersList = customerMap.values.toList();

    return Scaffold(
      backgroundColor: Constants.backgroundColor,
      appBar: AppBar(
        backgroundColor: Constants.backgroundColor,
        elevation: 0,
        centerTitle: false,
        title: const Text(
          'Notifikasi & Pelanggan',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Constants.primaryColor,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Sliding custom toggle tabs
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _showNotificationForm = true),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: _showNotificationForm ? Constants.primaryColor : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'Kirim Notifikasi',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _showNotificationForm ? Colors.white : Constants.primaryColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _showNotificationForm = false),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: !_showNotificationForm ? Constants.primaryColor : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'Daftar Pelanggan',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: !_showNotificationForm ? Colors.white : Constants.primaryColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 20),

            if (_showNotificationForm)
              // KIRIM NOTIFIKASI FORM
              Container(
                padding: const EdgeInsets.all(16.0),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade100),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha(4),
                      blurRadius: 6,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Form Notifikasi Baru',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Constants.textDark),
                    ),
                    const Divider(height: 20),

                    // Target Dropdown
                    const Text(
                      'Penerima Notifikasi',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey),
                    ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<int?>(
                      isExpanded: true,
                      initialValue: _selectedBuyerId,
                      decoration: InputDecoration(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        fillColor: Colors.grey.shade50,
                        filled: true,
                      ),
                      items: [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text('Semua Pembeli (Broadcast Promo)'),
                        ),
                        ...customersList.map((cust) {
                          return DropdownMenuItem<int?>(
                            value: cust['id'],
                            child: Text(cust['name']),
                          );
                        }),
                      ],
                      onChanged: (val) {
                        setState(() {
                          _selectedBuyerId = val;
                        });
                      },
                    ),

                    const SizedBox(height: 16),

                    // Type Dropdown
                    const Text(
                      'Tipe Notifikasi',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey),
                    ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: _selectedNotifType,
                      decoration: InputDecoration(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        fillColor: Colors.grey.shade50,
                        filled: true,
                      ),
                      items: const [
                        DropdownMenuItem(value: 'promo', child: Text('Promo Diskon / Menu')),
                        DropdownMenuItem(value: 'info', child: Text('Informasi Umum')),
                        DropdownMenuItem(value: 'order', child: Text('Status Pengiriman')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setState(() {
                            _selectedNotifType = val;
                          });
                        }
                      },
                    ),

                    const SizedBox(height: 16),

                    // Title
                    const Text(
                      'Judul Pesan',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _notifTitleController,
                      decoration: InputDecoration(
                        hintText: 'Contoh: Promo Sukun Pedas Manis!',
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Body
                    const Text(
                      'Isi Pesan Notifikasi',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _notifBodyController,
                      maxLines: 4,
                      decoration: InputDecoration(
                        hintText: 'Tulis pesan promo atau pengumuman Anda di sini...',
                        contentPadding: const EdgeInsets.all(12),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Submit Button
                    ElevatedButton(
                      onPressed: _isSendingNotif ? null : _sendNotification,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Constants.primaryColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        elevation: 0,
                      ),
                      child: _isSendingNotif
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                            )
                          : const Text(
                              'Kirim Notifikasi Push',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                    ),
                  ],
                ),
              )
            else
              // DAFTAR PELANGGAN
              customersList.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 40.0),
                        child: Text(
                          'Belum ada pembeli terdaftar dari pesanan.',
                          style: TextStyle(color: Colors.grey),
                        ),
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: customersList.length,
                      itemBuilder: (context, index) {
                        final customer = customersList[index];

                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey.shade100),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withAlpha(3),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: Constants.primaryColor.withAlpha(20),
                                child: Text(
                                  customer['name'].substring(0, 1).toUpperCase(),
                                  style: const TextStyle(color: Constants.primaryColor, fontWeight: FontWeight.bold),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      customer['name'],
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Constants.textDark),
                                    ),
                                    Text(
                                      '${customer['orderCount']} kali order di toko Anda',
                                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.send_outlined, color: Constants.primaryColor, size: 20),
                                tooltip: 'Kirim notif langsung',
                                onPressed: () {
                                  setState(() {
                                    _selectedBuyerId = customer['id'];
                                    _showNotificationForm = true; // Switch back to form
                                  });
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Penerima diatur ke: ${customer['name']}'),
                                      duration: const Duration(seconds: 1),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        );
                      },
                    ),
          ],
        ),
      ),
    );
  }

  // TAB 4: Account/Profile Tab
  Widget _buildAccountTab(AuthProvider authProvider) {
    return Scaffold(
      backgroundColor: Constants.backgroundColor,
      appBar: AppBar(
        backgroundColor: Constants.backgroundColor,
        elevation: 0,
        centerTitle: false,
        title: const Text(
          'Profil Akun',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Constants.primaryColor,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            // Profile Card Info
            Container(
              padding: const EdgeInsets.all(20.0),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.grey.shade100),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(5),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Container(
                    width: 70,
                    height: 70,
                    decoration: const BoxDecoration(
                      color: Constants.primaryColor,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.person,
                      size: 40,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    authProvider.user?.name ?? 'Seller Sukunin',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Constants.textDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    authProvider.user?.email ?? '',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Colors.grey,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: Constants.accentColor.withAlpha(30),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      'ROLE: ${authProvider.role.toUpperCase()}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Constants.accentColor,
                      ),
                    ),
                  ),
                  const Divider(height: 32),
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.storefront_outlined, color: Constants.primaryColor),
                    title: const Text('Nama Toko', style: TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(authProvider.user?.name ?? 'Toko Kripik Sukunin'),
                  ),
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.calendar_today_outlined, color: Constants.primaryColor),
                    title: const Text('Bergabung Pada', style: TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(_formatDate(authProvider.user?.createdAt)),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 32),

            // Logout Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _logout,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                icon: const Icon(Icons.logout_outlined, size: 20),
                label: const Text(
                  'Keluar dari Akun (Logout)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final productProvider = Provider.of<ProductProvider>(context);

    if (!authProvider.isAuthenticated) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final sellerProducts = productProvider.products
        .where((p) => p.sellerId == authProvider.user?.id)
        .toList();

    // Calculate real stats
    int totalRevenue = 0;
    for (var order in _orders) {
      totalRevenue += order.quantity * (order.price ?? 0);
    }
    final int uniqueBuyersCount = _orders.map((o) => o.buyerId).toSet().length;

    // Body widgets based on active index
    Widget bodyWidget;
    switch (_currentIndex) {
      case 0:
        bodyWidget = _buildDashboardTab(authProvider, productProvider, sellerProducts, totalRevenue, uniqueBuyersCount);
        break;
      case 1:
        bodyWidget = _buildOrdersTab(productProvider);
        break;
      case 2:
        bodyWidget = _buildProductsTab(sellerProducts, productProvider);
        break;
      case 3:
        bodyWidget = _buildNotificationsTab(productProvider);
        break;
      case 4:
        bodyWidget = _buildAccountTab(authProvider);
        break;
      default:
        bodyWidget = const Center(child: Text('Halaman tidak ditemukan.'));
    }

    return Scaffold(
      backgroundColor: Constants.backgroundColor,
      body: Stack(
        children: [
          bodyWidget,
          if (_isDeleting)
            Container(
              color: Colors.black26,
              child: const Center(
                child: CircularProgressIndicator(color: Constants.primaryColor),
              ),
            ),
        ],
      ),
      floatingActionButton: _currentIndex == 2
          ? FloatingActionButton(
              onPressed: () {
                Navigator.pushNamed(context, '/add-product');
              },
              backgroundColor: Constants.primaryColor,
              child: const Icon(Icons.add, color: Colors.white, size: 28),
            )
          : null,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        type: BottomNavigationBarType.fixed,
        selectedItemColor: Constants.primaryColor,
        unselectedItemColor: Colors.grey,
        selectedLabelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
        unselectedLabelStyle: const TextStyle(fontSize: 11),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.dashboard_outlined),
            activeIcon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.receipt_long_outlined),
            activeIcon: Icon(Icons.receipt_long),
            label: 'Pesanan',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.inventory_2_outlined),
            activeIcon: Icon(Icons.inventory_2),
            label: 'Katalog',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.notifications_active_outlined),
            activeIcon: Icon(Icons.notifications_active),
            label: 'Notifikasi',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: 'Akun',
          ),
        ],
      ),
    );
  }
}
