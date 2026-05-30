import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../providers/auth_provider.dart';
import '../providers/product_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/notification_provider.dart';
import '../models/order.dart';
import '../services/api_service.dart';
import '../utils/constants.dart';

class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key});

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  List<Order> _orders = [];
  bool _isLoading = false;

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
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAuthAndFetch();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      // Ensure product catalog is fetched so we can lookup prices offline
      final productProvider = Provider.of<ProductProvider>(context, listen: false);
      if (productProvider.products.isEmpty) {
        productProvider.fetchProducts().catchError((e) {
          debugPrint('Error fetching products: $e');
        });
      }
      _initialized = true;
    }
  }

  // Route protection check on start
  void _checkAuthAndFetch() {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    if (!authProvider.isAuthenticated) {
      Navigator.pushReplacementNamed(context, '/login');
      return;
    }
    if (authProvider.role != 'buyer') {
      Navigator.pushReplacementNamed(context, '/seller-dashboard');
      return;
    }

    _fetchOrders();
  }

  // Fetch orders from server
  Future<void> _fetchOrders() async {
    setState(() => _isLoading = true);
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    try {
      final orders = await ApiService.getOrders(
        authProvider.token!,
        authProvider.role,
        authProvider.user!.id,
      );
      setState(() => _orders = orders);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mengambil riwayat pesanan: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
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

  Future<void> _contactSeller(Order order) async {
    final text = 'Halo ${order.sellerName ?? "Penjual Sukunin"}, saya ingin bertanya mengenai status pesanan saya (#${order.id}) untuk produk "${order.productName ?? "Kripik Sukun"}" sebanyak ${order.quantity} pcs. Status saat ini: ${order.status.toUpperCase()}. Terima kasih.';
    final url = 'https://wa.me/6285722050806?text=${Uri.encodeComponent(text)}';
    final uri = Uri.parse(url);
    try {
      final bool launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched) {
        throw Exception('Tidak dapat membuka WhatsApp.');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tidak dapat membuka WhatsApp. Pastikan aplikasi WhatsApp terinstall.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: textColor,
          fontWeight: FontWeight.bold,
          fontSize: 11,
        ),
      ),
    );
  }

  Widget _buildPlaceholderImage() {
    return Container(
      color: Colors.grey.shade100,
      padding: const EdgeInsets.all(8),
      child: Image.asset(
        'assets/images/logo.png',
        fit: BoxFit.contain,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final cartProvider = Provider.of<CartProvider>(context);
    final notificationProvider = Provider.of<NotificationProvider>(context);

    if (!authProvider.isAuthenticated) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: Constants.backgroundColor,
      appBar: AppBar(
        backgroundColor: Constants.backgroundColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black87),
          onPressed: () {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              Navigator.pushReplacementNamed(context, '/home');
            }
          },
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Pesanan Saya',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Constants.primaryColor,
              ),
            ),
            Text(
              '${_groupedOrdersList.length} Transaksi',
              style: const TextStyle(
                fontSize: 12,
                color: Colors.grey,
              ),
            ),
          ],
        ),
        actions: [
          // Visual alignment with notification bell
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.notifications_none, color: Colors.black87, size: 28),
                onPressed: () {
                  // Mark notifications as read and navigate
                  notificationProvider.markAllAsRead(authProvider.token!).catchError((e) {
                    debugPrint('OrderHistoryScreen: Failed to mark notifications as read: $e');
                  });
                  Navigator.pushNamed(context, '/notifications');
                },
              ),
              if (notificationProvider.unreadCount > 0)
                Positioned(
                  right: 8,
                  top: 10,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                      color: Constants.accentColor,
                      shape: BoxShape.circle,
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 14,
                      minHeight: 14,
                    ),
                    child: Text(
                      '${notificationProvider.unreadCount}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _isLoading && _orders.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _fetchOrders,
              child: _orders.isEmpty
                  ? SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: Container(
                        height: MediaQuery.of(context).size.height * 0.7,
                        alignment: Alignment.center,
                        padding: const EdgeInsets.all(24.0),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: Constants.accentColor.withAlpha(20),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.receipt_long_outlined,
                                size: 80,
                                color: Constants.accentColor,
                              ),
                            ),
                            const SizedBox(height: 24),
                            const Text(
                              'Belum Ada Pesanan',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Constants.textDark,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Ayo jelajahi kripik sukun lezat kami dan buat pesanan pertama Anda sekarang!',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            const SizedBox(height: 24),
                            ElevatedButton(
                              onPressed: () {
                                Navigator.pushReplacementNamed(context, '/home');
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Constants.primaryColor,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                elevation: 0,
                              ),
                              child: const Text(
                                'Mulai Belanja',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                      itemCount: _groupedOrdersList.length,
                      itemBuilder: (context, index) {
                        final groupOrders = _groupedOrdersList[index];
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
                              _fetchOrders();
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
                                  color: Colors.black.withAlpha(8),
                                  blurRadius: 8,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Order card header
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.shopping_bag_outlined,
                                      size: 16,
                                      color: Constants.primaryColor,
                                    ),
                                    const SizedBox(width: 8),
                                    const Text(
                                      'Belanja',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                        color: Constants.textDark,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '•',
                                      style: TextStyle(color: Colors.grey.shade400),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      _formatDate(primaryOrder.createdAt),
                                      style: TextStyle(
                                        color: Colors.grey.shade600,
                                        fontSize: 11,
                                      ),
                                    ),
                                    const Spacer(),
                                    _buildStatusBadge(primaryOrder.status),
                                  ],
                                ),
                                
                                const Divider(height: 24, thickness: 0.8),
                          
                                // Product details (List of products)
                                Column(
                                  children: groupOrders.map((order) {
                                    final int itemPrice = order.price ?? 15000;
                                    final isLast = order == groupOrders.last;
                                    return Column(
                                      children: [
                                        Row(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            ClipRRect(
                                              borderRadius: BorderRadius.circular(10),
                                              child: SizedBox(
                                                width: 60,
                                                height: 60,
                                                child: _buildPlaceholderImage(),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    order.productName ?? 'Produk Sukunin',
                                                    style: const TextStyle(
                                                      fontWeight: FontWeight.bold,
                                                      fontSize: 14,
                                                      color: Constants.textDark,
                                                      height: 1.2,
                                                    ),
                                                    maxLines: 2,
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                  if (order.variantSize != null) ...[
                                                    const SizedBox(height: 4),
                                                    Text(
                                                      'Varian: ${order.variantSize}',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: Colors.grey.shade600,
                                                        fontWeight: FontWeight.w500,
                                                      ),
                                                    ),
                                                  ],
                                                  const SizedBox(height: 6),
                                                  Text(
                                                    '${order.quantity} Barang x Rp${_formatPrice(itemPrice)}',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: Colors.grey.shade600,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Row(
                                                    children: [
                                                      Icon(
                                                        Icons.storefront_outlined,
                                                        size: 13,
                                                        color: Colors.grey.shade500,
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        order.sellerName ?? 'Sukunin Seller',
                                                        style: TextStyle(
                                                          fontSize: 11,
                                                          color: Colors.grey.shade600,
                                                          ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                        if (!isLast) const Divider(height: 20, thickness: 0.5),
                                      ],
                                    );
                                  }).toList(),
                                ),
                          
                                const Divider(height: 24, thickness: 0.8),
                          
                                // Card Footer (Total & Contact Seller Button)
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Total Belanja',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey.shade500,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Rp${_formatPrice(grandTotal)}',
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.orange.shade800,
                                          ),
                                        ),
                                      ],
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: () => _contactSeller(primaryOrder),
                                      icon: const Icon(Icons.chat_bubble_outline, size: 14, color: Constants.primaryColor),
                                      label: const Text(
                                        'Hubungi Penjual',
                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Constants.primaryColor),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                        side: const BorderSide(color: Constants.primaryColor, width: 1.0),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: 2,
        onTap: (index) {
          if (index == 2) return; // Already on order history
          if (index == 0 || index == 3) {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              Navigator.pushReplacementNamed(context, '/home');
            }
          } else if (index == 1) {
            Navigator.pushReplacementNamed(context, '/cart');
          }
        },
        type: BottomNavigationBarType.fixed,
        selectedItemColor: Constants.primaryColor,
        unselectedItemColor: Colors.grey,
        selectedLabelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
        unselectedLabelStyle: const TextStyle(fontSize: 12),
        items: [
          const BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            label: 'Beranda',
          ),
          BottomNavigationBarItem(
            icon: Stack(
              children: [
                const Icon(Icons.shopping_cart_outlined),
                if (cartProvider.itemCount > 0)
                  Positioned(
                    right: 0,
                    top: 0,
                    child: Container(
                      padding: const EdgeInsets.all(1),
                      decoration: const BoxDecoration(
                        color: Constants.accentColor,
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 12,
                        minHeight: 12,
                      ),
                      child: Text(
                        '${cartProvider.itemCount}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 8,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            ),
            label: 'Keranjang',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.receipt_long),
            label: 'Pesanan',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            label: 'Akun',
          ),
        ],
      ),
    );
  }
}
