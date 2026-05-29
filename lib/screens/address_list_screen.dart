import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/address_provider.dart';

class AddressListScreen extends StatefulWidget {
  const AddressListScreen({super.key});

  @override
  State<AddressListScreen> createState() => _AddressListScreenState();
}

class _AddressListScreenState extends State<AddressListScreen> {
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final addressProvider = Provider.of<AddressProvider>(context, listen: false);
      if (authProvider.isAuthenticated) {
        addressProvider.fetchAddresses(authProvider.token!, authProvider.user!.id);
      }
      _initialized = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final addressProvider = Provider.of<AddressProvider>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daftar Alamat'),
        backgroundColor: const Color(0xFF2E7D32),
        foregroundColor: Colors.white,
      ),
      body: addressProvider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : addressProvider.addresses.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.location_off_outlined, size: 64, color: Colors.grey),
                      SizedBox(height: 16),
                      Text(
                        'Belum ada alamat pengiriman.',
                        style: TextStyle(fontSize: 16, color: Colors.grey, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'Tambahkan alamat untuk menghitung ongkos kirim.',
                        style: TextStyle(fontSize: 13, color: Colors.grey),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16.0),
                  itemCount: addressProvider.addresses.length,
                  itemBuilder: (context, index) {
                    final address = addressProvider.addresses[index];
                    final isSelected = addressProvider.selectedAddress?.id == address.id;

                    return GestureDetector(
                      onTap: () {
                        // Select this address and return
                        addressProvider.selectAddress(address);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Alamat pengiriman diubah ke: ${address.label}'),
                            backgroundColor: Colors.green,
                            duration: const Duration(seconds: 1),
                          ),
                        );
                        Navigator.pop(context);
                      },
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(14.0),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected ? const Color(0xFF2E7D32) : Colors.grey.shade200,
                            width: isSelected ? 1.8 : 1.0,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withAlpha(5),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Header Row
                            Row(
                              children: [
                                Text(
                                  address.label,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                    color: Color(0xFF1E281A),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                if (address.isDefault)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE8F5E9),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: const Color(0xFF2E7D32), width: 0.8),
                                    ),
                                    child: const Text(
                                      'Utama',
                                      style: TextStyle(
                                        color: Color(0xFF2E7D32),
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                const Spacer(),
                                // Actions
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    // Make Default (Utama)
                                    IconButton(
                                      icon: Icon(
                                        address.isDefault ? Icons.star : Icons.star_border,
                                        color: address.isDefault ? Colors.amber : Colors.grey.shade400,
                                      ),
                                      tooltip: 'Jadikan Alamat Utama',
                                      onPressed: address.isDefault
                                          ? null
                                          : () {
                                              addressProvider.setDefaultAddress(
                                                authProvider.token!,
                                                address.id,
                                                authProvider.user!.id,
                                              );
                                            },
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                    ),
                                    const SizedBox(width: 12),
                                    // Edit
                                    GestureDetector(
                                      onTap: () {
                                        Navigator.pushNamed(context, '/edit-address', arguments: address);
                                      },
                                      child: const Icon(Icons.edit_outlined, color: Colors.green, size: 20),
                                    ),
                                    const SizedBox(width: 12),
                                    // Delete
                                    GestureDetector(
                                      onTap: () {
                                        showDialog(
                                          context: context,
                                          builder: (ctx) => AlertDialog(
                                            backgroundColor: Colors.white,
                                            title: const Text('Hapus Alamat?'),
                                            content: Text('Apakah Anda yakin ingin menghapus alamat "${address.label}"?'),
                                            actions: [
                                              TextButton(
                                                onPressed: () => Navigator.pop(ctx),
                                                child: const Text('Batal'),
                                              ),
                                              TextButton(
                                                onPressed: () {
                                                  addressProvider.deleteAddress(
                                                    authProvider.token!,
                                                    address.id,
                                                    authProvider.user!.id,
                                                  );
                                                  Navigator.pop(ctx);
                                                },
                                                child: const Text('Hapus', style: TextStyle(color: Colors.red)),
                                              ),
                                            ],
                                          ),
                                        );
                                      },
                                      child: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const Divider(height: 16),
                            // Receiver Info
                            Text(
                              address.receiverName,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.black87),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              address.phoneNumber,
                              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                            ),
                            const SizedBox(height: 6),
                            // Address Info
                            Text(
                              '${address.addressLine}, Kec. ${address.district}, Kota ${address.city}, Kode Pos ${address.postalCode}',
                              style: TextStyle(fontSize: 12, color: Colors.grey.shade700, height: 1.3),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(16.0),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Colors.grey.shade200)),
        ),
        child: SafeArea(
          child: ElevatedButton.icon(
            onPressed: () {
              Navigator.pushNamed(context, '/add-address');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2E7D32),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 0,
            ),
            icon: const Icon(Icons.add),
            label: const Text(
              'Tambah Alamat Baru',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ),
    );
  }
}
