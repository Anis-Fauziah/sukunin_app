import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/address_provider.dart';
import '../utils/constants.dart';

class AddAddressScreen extends StatefulWidget {
  const AddAddressScreen({super.key});

  @override
  State<AddAddressScreen> createState() => _AddAddressScreenState();
}

class _AddAddressScreenState extends State<AddAddressScreen> {
  final _formKey = GlobalKey<FormState>();
  final _labelController = TextEditingController();
  final _receiverController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressLineController = TextEditingController();
  final _cityController = TextEditingController();
  final _districtController = TextEditingController();
  final _postalCodeController = TextEditingController();
  bool _isDefault = false;
  bool _isLoading = false;

  @override
  void dispose() {
    _labelController.dispose();
    _receiverController.dispose();
    _phoneController.dispose();
    _addressLineController.dispose();
    _cityController.dispose();
    _districtController.dispose();
    _postalCodeController.dispose();
    super.dispose();
  }

  Future<void> _saveAddress() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
    });

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final addressProvider = Provider.of<AddressProvider>(context, listen: false);

    final addressData = {
      'label': _labelController.text.trim(),
      'receiver_name': _receiverController.text.trim(),
      'phone_number': _phoneController.text.trim(),
      'address_line': _addressLineController.text.trim(),
      'city': _cityController.text.trim(),
      'district': _districtController.text.trim(),
      'postal_code': _postalCodeController.text.trim(),
      'is_default': _isDefault ? 1 : 0,
    };

    try {
      await addressProvider.addAddress(
        authProvider.token!,
        addressData,
        authProvider.user!.id,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Alamat berhasil ditambahkan!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menyimpan alamat: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Widget _buildFieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6.0),
      child: Text(
        label,
        style: const TextStyle(
          color: Color(0xFF2E7D32),
          fontWeight: FontWeight.bold,
          fontSize: 14,
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
        fillColor: Colors.white,
        filled: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF2E7D32), width: 1.5),
        ),
        prefixIcon: Container(
          margin: const EdgeInsets.all(8),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: const Color(0xFFE8F5E9),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: const Color(0xFF2E7D32), size: 18),
        ),
      ),
      validator: validator,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Constants.backgroundColor,
      appBar: AppBar(
        title: const Text('Tambah Alamat Baru'),
        backgroundColor: const Color(0xFF2E7D32),
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildFieldLabel('Label Alamat (e.g. Rumah, Kantor)'),
                    _buildTextField(
                      controller: _labelController,
                      hintText: 'Masukkan label alamat',
                      icon: Icons.tag,
                      validator: (v) => v == null || v.isEmpty ? 'Label tidak boleh kosong' : null,
                    ),
                    const SizedBox(height: 16),

                    _buildFieldLabel('Nama Penerima'),
                    _buildTextField(
                      controller: _receiverController,
                      hintText: 'Masukkan nama penerima',
                      icon: Icons.person_outline,
                      validator: (v) => v == null || v.isEmpty ? 'Nama penerima tidak boleh kosong' : null,
                    ),
                    const SizedBox(height: 16),

                    _buildFieldLabel('Nomor Telepon Penerima'),
                    _buildTextField(
                      controller: _phoneController,
                      hintText: 'Masukkan nomor telepon',
                      icon: Icons.phone_outlined,
                      keyboardType: TextInputType.phone,
                      validator: (v) => v == null || v.isEmpty ? 'Nomor telepon tidak boleh kosong' : null,
                    ),
                    const SizedBox(height: 16),

                    _buildFieldLabel('Alamat Lengkap'),
                    _buildTextField(
                      controller: _addressLineController,
                      hintText: 'Masukkan jalan, nomor rumah, RT/RW',
                      icon: Icons.location_on_outlined,
                      maxLines: 3,
                      validator: (v) => v == null || v.isEmpty ? 'Alamat lengkap tidak boleh kosong' : null,
                    ),
                    const SizedBox(height: 16),

                    _buildFieldLabel('Kota / Kabupaten'),
                    _buildTextField(
                      controller: _cityController,
                      hintText: 'Masukkan kota atau kabupaten',
                      icon: Icons.location_city_outlined,
                      validator: (v) => v == null || v.isEmpty ? 'Kota tidak boleh kosong' : null,
                    ),
                    const SizedBox(height: 16),

                    _buildFieldLabel('Kecamatan'),
                    _buildTextField(
                      controller: _districtController,
                      hintText: 'Masukkan kecamatan',
                      icon: Icons.map_outlined,
                      validator: (v) => v == null || v.isEmpty ? 'Kecamatan tidak boleh kosong' : null,
                    ),
                    const SizedBox(height: 16),

                    _buildFieldLabel('Kode Pos'),
                    _buildTextField(
                      controller: _postalCodeController,
                      hintText: 'Masukkan kode pos',
                      icon: Icons.pin_drop_outlined,
                      keyboardType: TextInputType.number,
                      validator: (v) => v == null || v.isEmpty ? 'Kode pos tidak boleh kosong' : null,
                    ),
                    const SizedBox(height: 16),

                    Row(
                      children: [
                        Checkbox(
                          value: _isDefault,
                          activeColor: const Color(0xFF2E7D32),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() {
                                _isDefault = val;
                              });
                            }
                          },
                        ),
                        const Text(
                          'Jadikan alamat utama / default',
                          style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1E281A)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    ElevatedButton(
                      onPressed: _saveAddress,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2E7D32),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.save_outlined),
                          SizedBox(width: 8),
                          Text(
                            'Simpan Alamat',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
