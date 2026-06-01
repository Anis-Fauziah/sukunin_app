import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../services/fcm_service.dart';
import '../models/order.dart';
import '../utils/constants.dart';

class OrderNotificationScreen extends StatefulWidget {
  const OrderNotificationScreen({super.key});

  @override
  State<OrderNotificationScreen> createState() => _OrderNotificationScreenState();
}

class _OrderNotificationScreenState extends State<OrderNotificationScreen> {
  List<Order> _orders = [];
  bool _isLoading = false;
  WebSocketChannel? _channel;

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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAuthAndFetch();
    });
  }

  @override
  void dispose() {
    _channel?.sink.close();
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

    _fetchOrders();
    _connectWebSocket();
  }

  // Connects to backup WebSocket server for real-time notifications
  void _connectWebSocket() {
    try {
      _channel = WebSocketChannel.connect(Uri.parse(Constants.wsUrl));
      _channel!.stream.listen((message) {
        debugPrint('WS: Message received: $message');
        final Map<String, dynamic> data = jsonDecode(message);
        if (data['event'] == 'NEW_ORDER') {
          _fetchOrders(); // Reload order list
          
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
        debugPrint('WS: Error occurred: $err');
      }, onDone: () {
        debugPrint('WS: Connection closed');
      });
    } catch (e) {
      debugPrint('WS: Connection failed: $e');
    }
  }

  // Fetch orders from API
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
            content: Text('Gagal mengambil pesanan: $e'),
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

  // Updates order status on the backend (triggers FCM to buyer)
  Future<void> _updateStatus(int orderId, String status) async {
    setState(() => _isLoading = true);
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
      await _fetchOrders(); // Refresh order lists
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mengubah status: $e'),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Constants.backgroundColor,
      appBar: AppBar(
        title: const Text('Pesanan Masuk (Real-time)'),
        backgroundColor: Constants.primaryColor,
        foregroundColor: Colors.white,
      ),
      body: _isLoading && _orders.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _fetchOrders,
              child: _orders.isEmpty
                  ? const Center(
                      child: Text(
                        'Belum ada pesanan masuk.',
                        style: TextStyle(fontSize: 16, color: Colors.grey),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(12.0),
                      itemCount: _groupedOrdersList.length,
                      itemBuilder: (context, index) {
                        final groupOrders = _groupedOrdersList[index];
                        final primaryOrder = groupOrders.first;
                        final List<String> statuses = ['pending', 'diproses', 'dikirim', 'selesai'];

                        return Card(
                          margin: const EdgeInsets.only(bottom: 12.0),
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      primaryOrder.transactionId != null && primaryOrder.transactionId!.isNotEmpty
                                          ? 'Transaksi #${primaryOrder.transactionId}'
                                          : 'Order #${primaryOrder.id}',
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: Constants.primaryColor.withAlpha(25),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        primaryOrder.status.toUpperCase(),
                                        style: const TextStyle(
                                          color: Constants.primaryColor,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const Divider(),
                                ...groupOrders.map((orderItem) {
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 6.0),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Produk: ${orderItem.productName ?? 'Produk Sukunin'}',
                                          style: const TextStyle(fontWeight: FontWeight.bold),
                                        ),
                                        Text(
                                          'Varian: ${orderItem.variantSize ?? "-"} • Jumlah: ${orderItem.quantity} pcs',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                        const SizedBox(height: 2),
                                      ],
                                    ),
                                  );
                                }),
                                const Divider(height: 10),
                                Text(
                                  'Pembeli: ${primaryOrder.buyerName ?? 'Pembeli'}',
                                  style: const TextStyle(fontWeight: FontWeight.w500),
                                ),
                                if (primaryOrder.notes != null && primaryOrder.notes!.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'Catatan: ${primaryOrder.notes}',
                                    style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: Colors.orange),
                                  ),
                                ],
                                const SizedBox(height: 12),
                                const Text(
                                  'Perbarui Status:',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: statuses.map((status) {
                                    final isCurrent = primaryOrder.status == status;
                                    return ElevatedButton(
                                      onPressed: isCurrent ? null : () => _updateStatus(primaryOrder.id, status),
                                      style: ElevatedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        backgroundColor: isCurrent ? Colors.grey : Constants.primaryColor,
                                        foregroundColor: Colors.white,
                                      ),
                                      child: Text(status),
                                    );
                                  }).toList(),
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
}
