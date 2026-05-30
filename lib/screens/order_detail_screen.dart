import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/order.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../utils/constants.dart';

class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({super.key});

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  List<Order> _ordersList = [];
  bool _isLoading = false;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final args = ModalRoute.of(context)!.settings.arguments;
      if (args is Order) {
        _ordersList = [args];
      } else if (args is List<Order>) {
        _ordersList = args;
      }
      _initialized = true;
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
    return '${parsed.day.toString().padLeft(2, '0')} ${months[parsed.month - 1]} ${parsed.year} ${parsed.hour.toString().padLeft(2, '0')}:${parsed.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _updateStatus(String status) async {
    if (_ordersList.isEmpty) return;
    
    setState(() => _isLoading = true);
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    
    try {
      await ApiService.updateOrderStatus(
        authProvider.token!,
        _ordersList.first.id,
        status,
      );
      
      // Update local state for all items in the transaction group
      setState(() {
        _ordersList = _ordersList.map((order) {
          return Order(
            id: order.id,
            buyerId: order.buyerId,
            sellerId: order.sellerId,
            productId: order.productId,
            variantId: order.variantId,
            variantSize: order.variantSize,
            price: order.price,
            quantity: order.quantity,
            status: status,
            productName: order.productName,
            buyerName: order.buyerName,
            sellerName: order.sellerName,
            createdAt: order.createdAt,
            addressId: order.addressId,
            notes: order.notes,
            paymentMethod: order.paymentMethod,
            deliveryFee: order.deliveryFee,
            totalAmount: order.totalAmount,
            grandTotal: order.grandTotal,
            transactionId: order.transactionId,
            buyerEmail: order.buyerEmail,
            buyerPhone: order.buyerPhone,
            sellerEmail: order.sellerEmail,
            sellerPhone: order.sellerPhone,
            addressReceiverName: order.addressReceiverName,
            addressPhoneNumber: order.addressPhoneNumber,
            addressLine: order.addressLine,
            addressCity: order.addressCity,
            addressDistrict: order.addressDistrict,
            addressPostalCode: order.addressPostalCode,
            addressNotes: order.addressNotes,
          );
        }).toList();
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Status pesanan diubah ke: ${status.toUpperCase()}'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memperbarui status: $e'),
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

  Widget _buildStatusHeader(String status) {
    Color color;
    IconData icon;
    String title;
    String desc;

    switch (status.toLowerCase()) {
      case 'pending':
        color = Constants.accentColor;
        icon = Icons.hourglass_empty;
        title = 'Menunggu Konfirmasi';
        desc = 'Menunggu penjual memproses pesanan ini.';
        break;
      case 'diproses':
        color = Colors.blue;
        icon = Icons.restaurant;
        title = 'Sedang Diproses';
        desc = 'Kripik sukun sedang disiapkan oleh penjual.';
        break;
      case 'dikirim':
        color = Colors.purple;
        icon = Icons.local_shipping;
        title = 'Sedang Dikirim';
        desc = 'Kurir sedang mengantar pesanan Anda.';
        break;
      case 'selesai':
        color = Constants.primaryColor;
        icon = Icons.check_circle;
        title = 'Pesanan Selesai';
        desc = 'Pesanan telah diterima dan transaksi sukses.';
        break;
      default:
        color = Colors.grey;
        icon = Icons.help_outline;
        title = status.toUpperCase();
        desc = '-';
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: color.withAlpha(20),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withAlpha(60), width: 1),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: color,
            radius: 24,
            child: Icon(icon, color: Colors.white, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: color),
                ),
                const SizedBox(height: 4),
                Text(
                  desc,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700, height: 1.3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final isSeller = authProvider.role == 'seller';

    if (_ordersList.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Detail Pesanan')),
        body: const Center(child: Text('Data pesanan tidak ditemukan')),
      );
    }

    final primaryOrder = _ordersList.first;
    final itemSubtotal = _ordersList.fold<int>(0, (sum, item) => sum + ((item.price ?? 0) * item.quantity));
    final deliveryFee = primaryOrder.deliveryFee ?? 0;
    final grandTotal = primaryOrder.grandTotal ?? (itemSubtotal + deliveryFee);

    return Scaffold(
      backgroundColor: Constants.backgroundColor,
      appBar: AppBar(
        title: Text(primaryOrder.transactionId != null && primaryOrder.transactionId!.isNotEmpty
            ? 'Detail Pesanan'
            : 'Detail Pesanan #${primaryOrder.id}'),
        backgroundColor: Constants.primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Status Header
                  _buildStatusHeader(primaryOrder.status),
                  const SizedBox(height: 16),

                  // Order Metadata
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Waktu Pemesanan', style: TextStyle(fontSize: 11, color: Colors.grey)),
                            const SizedBox(height: 4),
                            Text(
                              _formatDate(primaryOrder.createdAt),
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Constants.textDark),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const Text('Metode Pembayaran', style: TextStyle(fontSize: 11, color: Colors.grey)),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.orange.shade50,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                primaryOrder.paymentMethod ?? 'COD',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.orange),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Buyer Information Card (Seller Only or Buyer viewable)
                  _buildBuyerInfoCard(),
                  const SizedBox(height: 16),

                  // Delivery Address Card
                  _buildAddressCard(),
                  const SizedBox(height: 16),

                  // Products Card
                  _buildProductsCard(),
                  const SizedBox(height: 16),

                  // Order Summary Card
                  _buildSummaryCard(itemSubtotal, deliveryFee, grandTotal),
                  const SizedBox(height: 24),

                  // Update Status Section (Seller only)
                  if (isSeller) _buildStatusUpdateSection(),
                  const SizedBox(height: 20),
                ],
              ),
            ),
    );
  }

  Widget _buildBuyerInfoCard() {
    if (_ordersList.isEmpty) return const SizedBox.shrink();
    final primaryOrder = _ordersList.first;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.person, color: Constants.primaryColor, size: 20),
              SizedBox(width: 8),
              Text(
                'Informasi Pembeli',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Constants.textDark),
              ),
            ],
          ),
          const Divider(height: 20),
          _buildInfoRow('Nama Lengkap', primaryOrder.buyerName ?? 'Pembeli Sukunin'),
          const SizedBox(height: 8),
          _buildInfoRow('Email', primaryOrder.buyerEmail ?? '-'),
          const SizedBox(height: 8),
          _buildInfoRow('Nomor HP', primaryOrder.buyerPhone ?? '-'),
        ],
      ),
    );
  }

  Widget _buildAddressCard() {
    if (_ordersList.isEmpty) return const SizedBox.shrink();
    final primaryOrder = _ordersList.first;
    final hasAddress = primaryOrder.addressLine != null;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.location_on, color: Constants.primaryColor, size: 20),
              SizedBox(width: 8),
              Text(
                'Alamat Pengiriman',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Constants.textDark),
              ),
            ],
          ),
          const Divider(height: 20),
          if (hasAddress) ...[
            _buildInfoRow('Penerima', '${primaryOrder.addressReceiverName} (${primaryOrder.addressPhoneNumber})'),
            const SizedBox(height: 8),
            _buildInfoRow(
              'Alamat Lengkap',
              '${primaryOrder.addressLine}, Kec. ${primaryOrder.addressDistrict ?? "-"}, Kota ${primaryOrder.addressCity ?? "-"}, ${primaryOrder.addressPostalCode ?? ""}',
            ),
            if (primaryOrder.addressNotes != null && primaryOrder.addressNotes!.isNotEmpty) ...[
              const SizedBox(height: 8),
              _buildInfoRow('Catatan Alamat', primaryOrder.addressNotes!, isItalic: true),
            ],
            if (primaryOrder.notes != null && primaryOrder.notes!.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.shade100, width: 0.5),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.bookmark_outline, size: 14, color: Colors.orange),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Catatan Pesanan: ${primaryOrder.notes}',
                        style: TextStyle(fontSize: 11, color: Colors.orange.shade900, fontStyle: FontStyle.italic),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ] else ...[
            const Text(
              'Tidak ada informasi alamat pengiriman.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildProductsCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.shopping_bag, color: Constants.primaryColor, size: 20),
              SizedBox(width: 8),
              Text(
                'Produk Dipesan',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Constants.textDark),
              ),
            ],
          ),
          const Divider(height: 20),
          ..._ordersList.map((orderItem) {
            final isLast = orderItem == _ordersList.last;
            return Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Image.asset(
                        'assets/images/logo.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            orderItem.productName ?? 'Kripik Sukunin',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Constants.textDark),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Varian: ${orderItem.variantSize ?? '-'}',
                            style: const TextStyle(fontSize: 11, color: Colors.grey),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Harga: Rp${_formatPrice(orderItem.price ?? 0)}',
                            style: const TextStyle(fontSize: 11, color: Colors.orange, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      'x${orderItem.quantity}',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ],
                ),
                if (!isLast) const Divider(height: 20, thickness: 0.5),
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(int itemSubtotal, int deliveryFee, int grandTotal) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.receipt_long, color: Constants.primaryColor, size: 20),
              SizedBox(width: 8),
              Text(
                'Ringkasan Biaya',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Constants.textDark),
              ),
            ],
          ),
          const Divider(height: 20),
          _buildPriceRow('Subtotal Produk', itemSubtotal),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Biaya Pengiriman', style: TextStyle(fontSize: 12, color: Colors.grey)),
              deliveryFee == 0
                  ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        'Gratis Ongkir',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.green),
                      ),
                    )
                  : Text(
                      'Rp${_formatPrice(deliveryFee)}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Constants.textDark),
                    ),
            ],
          ),
          const Divider(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Total Pembayaran', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Constants.textDark)),
              Text(
                'Rp${_formatPrice(grandTotal)}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.orange),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusUpdateSection() {
    if (_ordersList.isEmpty) return const SizedBox.shrink();
    final primaryOrder = _ordersList.first;
    final currentStatus = primaryOrder.status.toLowerCase();
    final statuses = ['pending', 'diproses', 'dikirim', 'selesai'];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Perbarui Status Pesanan (Seller Only)',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Constants.primaryColor),
          ),
          const SizedBox(height: 12),
          Row(
            children: statuses.map((status) {
              final isSelected = currentStatus == status;
              String label;
              Color btnColor;
              switch (status) {
                case 'pending':
                  label = 'Menunggu';
                  btnColor = Constants.accentColor;
                  break;
                case 'diproses':
                  label = 'Proses';
                  btnColor = Colors.blue;
                  break;
                case 'dikirim':
                  label = 'Kirim';
                  btnColor = Colors.purple;
                  break;
                case 'selesai':
                  label = 'Selesai';
                  btnColor = Constants.primaryColor;
                  break;
                default:
                  label = status;
                  btnColor = Colors.grey;
              }

              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2.0),
                  child: ElevatedButton(
                    onPressed: isSelected ? null : () => _updateStatus(status),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: btnColor,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: btnColor.withAlpha(50),
                      disabledForegroundColor: btnColor,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: Text(
                      label,
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {bool isItalic = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Constants.textDark,
            fontStyle: isItalic ? FontStyle.italic : FontStyle.normal,
          ),
        ),
      ],
    );
  }

  Widget _buildPriceRow(String label, int amount) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
        Text(
          'Rp${_formatPrice(amount)}',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Constants.textDark),
        ),
      ],
    );
  }
}
