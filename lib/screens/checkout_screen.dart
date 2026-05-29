import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/address_provider.dart';
import '../providers/cart_provider.dart';
import '../models/address.dart';
import '../utils/constants.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _notesController = TextEditingController();
  String _paymentMethod = 'COD'; // Default is COD. Options: 'COD', 'Transfer'
  
  int _shippingFee = 0;
  bool _calculatingShipping = false;
  Address? _lastAddress;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    
    // Ensure we fetch addresses for the user if not already initialized
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final addressProvider = Provider.of<AddressProvider>(context, listen: false);
    
    if (!_initialized) {
      if (authProvider.isAuthenticated) {
        addressProvider.fetchAddresses(authProvider.token!, authProvider.user!.id);
      }
      _initialized = true;
    }

    // Monitor selected address changes to update shipping cost
    final currentAddress = addressProvider.selectedAddress;
    if (currentAddress != _lastAddress) {
      _lastAddress = currentAddress;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _updateShippingFee();
      });
    }
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _updateShippingFee() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final addressProvider = Provider.of<AddressProvider>(context, listen: false);
    final cartProvider = Provider.of<CartProvider>(context, listen: false);
    
    if (addressProvider.selectedAddress == null) {
      setState(() {
        _shippingFee = 0;
      });
      return;
    }

    setState(() {
      _calculatingShipping = true;
    });
    try {
      final fee = await addressProvider.calculateShippingCost(
        authProvider.token!,
        cartProvider.totalAmount,
      );
      if (mounted) {
        setState(() {
          _shippingFee = fee;
        });
      }
    } catch (e) {
      debugPrint('Checkout: Error calculating shipping: $e');
    } finally {
      if (mounted) {
        setState(() {
          _calculatingShipping = false;
        });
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

  Future<void> _processCheckout() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final addressProvider = Provider.of<AddressProvider>(context, listen: false);
    final cartProvider = Provider.of<CartProvider>(context, listen: false);

    if (addressProvider.selectedAddress == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Silakan pilih alamat pengiriman terlebih dahulu'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    try {
      final subtotal = cartProvider.totalAmount;
      final grandTotal = subtotal + _shippingFee;

      await cartProvider.checkout(
        token: authProvider.token!,
        addressId: addressProvider.selectedAddress!.id,
        notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
        paymentMethod: _paymentMethod,
        deliveryFee: _shippingFee,
        totalAmount: subtotal,
        grandTotal: grandTotal,
      );

      if (mounted) {
        // Show success and redirect to home / order history
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Row(
              children: [
                Icon(Icons.check_circle, color: Colors.green, size: 28),
                SizedBox(width: 8),
                Expanded(
                  child: Text('Pesanan Berhasil'),
                ),
              ],
            ),
            content: const Text('Pesanan Anda telah berhasil dibuat dan segera diproses oleh penjual.'),
            actions: [
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx); // Close dialog
                  Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
                  Navigator.pushNamed(context, '/order-history');
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Constants.primaryColor,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: const Text('Lihat Pesanan Saya'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Checkout gagal: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cartProvider = Provider.of<CartProvider>(context);
    final addressProvider = Provider.of<AddressProvider>(context);
    
    final selectedAddress = addressProvider.selectedAddress;
    final subtotal = cartProvider.totalAmount;
    final grandTotal = subtotal + _shippingFee;

    return Scaffold(
      backgroundColor: Constants.backgroundColor,
      appBar: AppBar(
        title: const Text('Checkout Pesanan'),
        backgroundColor: Constants.primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: cartProvider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Visual Progress Indicator
                  _buildStepsIndicator(),
                  const SizedBox(height: 20),

                  // STEP 1: Delivery Address
                  _buildAddressSection(selectedAddress),
                  const SizedBox(height: 16),

                  // STEP 2: Payment Method
                  _buildPaymentSection(),
                  const SizedBox(height: 16),

                  // STEP 3: Order Notes
                  _buildNotesSection(),
                  const SizedBox(height: 16),

                  // STEP 4: Order Summary
                  _buildSummarySection(cartProvider),
                  const SizedBox(height: 24),

                  // Grand Total Info and Submit Button
                  _buildCheckoutActions(grandTotal, selectedAddress != null),
                  const SizedBox(height: 20),
                ],
              ),
            ),
    );
  }

  Widget _buildStepsIndicator() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _buildStepNode('1', 'Alamat', true),
          _buildStepConnector(),
          _buildStepNode('2', 'Bayar', true),
          _buildStepConnector(),
          _buildStepNode('3', 'Catatan', true),
          _buildStepConnector(),
          _buildStepNode('4', 'Ringkasan', true),
        ],
      ),
    );
  }

  Widget _buildStepNode(String num, String label, bool active) {
    return Column(
      children: [
        CircleAvatar(
          radius: 12,
          backgroundColor: active ? Constants.primaryColor : Colors.grey.shade300,
          child: Text(
            num,
            style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: active ? FontWeight.bold : FontWeight.normal,
            color: active ? Constants.textDark : Colors.grey,
          ),
        ),
      ],
    );
  }

  Widget _buildStepConnector() {
    return Expanded(
      child: Container(
        height: 1.5,
        color: Colors.grey.shade300,
        margin: const EdgeInsets.only(bottom: 14),
      ),
    );
  }

  Widget _buildAddressSection(Address? selectedAddress) {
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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Row(
                  children: [
                    Icon(Icons.location_on, color: Constants.primaryColor, size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Alamat Pengiriman',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Constants.textDark),
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pushNamed(context, '/addresses');
                },
                child: Text(
                  selectedAddress != null ? 'Ubah' : 'Pilih',
                  style: const TextStyle(color: Constants.primaryColor, fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),
            ],
          ),
          const Divider(height: 12),
          if (selectedAddress != null) ...[
            Text(
              '${selectedAddress.receiverName} • ${selectedAddress.phoneNumber}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            const SizedBox(height: 4),
            Text(
              '${selectedAddress.addressLine}, Kec. ${selectedAddress.district}, Kota ${selectedAddress.city}, ${selectedAddress.postalCode}',
              style: TextStyle(color: Colors.grey.shade700, fontSize: 12, height: 1.3),
            ),
            if (selectedAddress.notes != null && selectedAddress.notes!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.shade100, width: 0.5),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.bookmark_outline, size: 14, color: Colors.orange),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Catatan: ${selectedAddress.notes}',
                        style: TextStyle(fontSize: 11, color: Colors.orange.shade900, fontStyle: FontStyle.italic),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ] else ...[
            Container(
              padding: const EdgeInsets.symmetric(vertical: 20),
              alignment: Alignment.center,
              child: Column(
                children: [
                  Icon(Icons.location_off_outlined, color: Colors.grey.shade400, size: 40),
                  const SizedBox(height: 8),
                  const Text(
                    'Belum ada alamat dipilih',
                    style: TextStyle(fontSize: 13, color: Colors.grey, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton(
                    onPressed: () {
                      Navigator.pushNamed(context, '/addresses');
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Constants.primaryColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      elevation: 0,
                    ),
                    child: const Text('Pilih Alamat Sekarang', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPaymentSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: RadioGroup<String>(
        groupValue: _paymentMethod,
        onChanged: (val) {
          if (val != null) {
            setState(() {
              _paymentMethod = val;
            });
          }
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.payment, color: Constants.primaryColor, size: 20),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Metode Pembayaran',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Constants.textDark),
                  ),
                ),
              ],
            ),
            const Divider(height: 20),
            
            // COD Card Option
            _buildPaymentOptionCard(
              value: 'COD',
              title: 'Cash On Delivery (COD)',
              subtitle: 'Bayar tunai di tempat saat kripik sukun tiba di rumah Anda.',
              icon: Icons.delivery_dining_outlined,
            ),
            const SizedBox(height: 10),

            // Transfer Card Option
            _buildPaymentOptionCard(
              value: 'Transfer',
              title: 'Transfer Bank (Manual)',
              subtitle: 'Transfer ke rekening BCA/Mandiri kami. Unggah bukti setelah checkout.',
              icon: Icons.account_balance_outlined,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentOptionCard({
    required String value,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final isSelected = _paymentMethod == value;
    return GestureDetector(
      onTap: () {
        setState(() {
          _paymentMethod = value;
        });
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected ? Constants.primaryColor.withAlpha(8) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? Constants.primaryColor : Colors.grey.shade200,
            width: isSelected ? 1.8 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, color: isSelected ? Constants.primaryColor : Colors.grey, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: isSelected ? Constants.primaryColor : Constants.textDark,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 10, color: Colors.grey.shade600, height: 1.3),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Radio<String>(
              value: value,
              activeColor: Constants.primaryColor,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotesSection() {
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
              Icon(Icons.notes, color: Constants.primaryColor, size: 20),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Catatan Tambahan untuk Penjual',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Constants.textDark),
                ),
              ),
            ],
          ),
          const Divider(height: 20),
          TextField(
            controller: _notesController,
            maxLines: 2,
            decoration: InputDecoration(
              hintText: 'Contoh: Kripik tolong dibungkus bubble wrap tambahan, atau instruksi letak rumah.',
              hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 12),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              contentPadding: const EdgeInsets.all(12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummarySection(CartProvider cartProvider) {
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
              Expanded(
                child: Text(
                  'Ringkasan Pesanan',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Constants.textDark),
                ),
              ),
            ],
          ),
          const Divider(height: 20),

          // Items List
          ...cartProvider.items.values.map((item) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.product.name,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Constants.textDark),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          'Ukuran: ${item.variant.sizeName} (x${item.quantity})',
                          style: const TextStyle(fontSize: 10, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    'Rp${_formatPrice(item.variant.price * item.quantity)}',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Constants.textDark),
                  ),
                ],
              ),
            );
          }),

          const Divider(height: 20),

          // Calculation details
          _buildSummaryPriceRow('Subtotal Belanja', cartProvider.totalAmount),
          const SizedBox(height: 8),
          
          // Shipping cost line
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Ongkos Kirim', style: TextStyle(fontSize: 12, color: Colors.grey)),
              _calculatingShipping
                  ? const SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(strokeWidth: 1.5),
                    )
                  : cartProvider.totalAmount >= 100000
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
                          'Rp${_formatPrice(_shippingFee)}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Constants.textDark),
                        ),
            ],
          ),
          
          if (cartProvider.totalAmount >= 100000) ...[
            const SizedBox(height: 6),
            Text(
              'Selamat! Belanjaan Anda >= Rp100.000, Anda mendapat Bebas Ongkir.',
              style: TextStyle(fontSize: 9, color: Colors.green.shade800, fontWeight: FontWeight.bold),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSummaryPriceRow(String label, int amount) {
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

  Widget _buildCheckoutActions(int grandTotal, bool hasAddress) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Total Pembayaran', style: TextStyle(fontSize: 11, color: Colors.grey)),
                const SizedBox(height: 2),
                Text(
                  'Rp${_formatPrice(grandTotal)}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.orange,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          ElevatedButton(
            onPressed: !hasAddress || _calculatingShipping ? null : _processCheckout,
            style: ElevatedButton.styleFrom(
              backgroundColor: Constants.primaryColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 0,
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Konfirmasi Pesanan',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                SizedBox(width: 6),
                Icon(Icons.check_circle_outline, size: 18),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
