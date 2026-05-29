import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/address.dart';
import '../providers/auth_provider.dart';
import '../providers/address_provider.dart';
import '../utils/constants.dart';

class EditAddressScreen extends StatefulWidget {
  const EditAddressScreen({super.key});

  @override
  State<EditAddressScreen> createState() => _EditAddressScreenState();
}

class _EditAddressScreenState extends State<EditAddressScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _labelController;
  late TextEditingController _receiverController;
  late TextEditingController _phoneController;
  late TextEditingController _addressLineController;
  late TextEditingController _cityController;
  late TextEditingController _districtController;
  late TextEditingController _postalCodeController;

  bool _isDefault = false;
  bool _isLoading = false;
  bool _argumentsLoaded = false;
  late Address _address;

  @override
  void dispose() {
    if (_argumentsLoaded) {
      _labelController.dispose();
      _receiverController.dispose();
      _phoneController.dispose();
      _addressLineController.dispose();
      _cityController.dispose();
      _districtController.dispose();
      _postalCodeController.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_argumentsLoaded) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is Address) {
        _address = args;
        _labelController = TextEditingController(text: _address.label);
        _receiverController = TextEditingController(text: _address.receiverName);
        _phoneController = TextEditingController(text: _address.phoneNumber);
        _addressLineController = TextEditingController(text: _address.addressLine);
        _cityController = TextEditingController(text: _address.city);
        _districtController = TextEditingController(text: _address.district);
        _postalCodeController = TextEditingController(text: _address.postalCode);
        _isDefault = _address.isDefault;
      }
      _argumentsLoaded = true;
    }
  }

  Future<void> _updateAddress() async {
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
      await addressProvider.updateAddress(
        authProvider.token!,
        _address.id,
        addressData,
        authProvider.user!.id,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Alamat berhasil diperbarui!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memperbarui alamat: $e'),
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
    if (!_argumentsLoaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: Constants.backgroundColor,
      appBar: AppBar(
        title: const Text('Ubah Alamat'),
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
                      onPressed: _updateAddress,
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
                            'Simpan Perubahan',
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
