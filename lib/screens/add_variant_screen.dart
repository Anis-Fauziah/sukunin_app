import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/product.dart';
import '../providers/auth_provider.dart';
import '../providers/product_provider.dart';
import '../utils/constants.dart';

class AddVariantScreen extends StatefulWidget {
  const AddVariantScreen({super.key});

  @override
  State<AddVariantScreen> createState() => _AddVariantScreenState();
}

class _AddVariantScreenState extends State<AddVariantScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _sizeNameController;
  TextEditingController? _weightGramController;
  late TextEditingController _priceController;
  late TextEditingController _stockController;
  TextEditingController? _skuController;

  bool _isAvailable = true;
  bool _isLoading = false;
  bool _initialized = false;
  late Product _product;

  @override
  void initState() {
    super.initState();
    _sizeNameController = TextEditingController();
    _weightGramController = TextEditingController();
    _priceController = TextEditingController();
    _stockController = TextEditingController();
    _skuController = TextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is Product) {
        _product = args;
      }
      _initialized = true;
    }
  }

  @override
  void dispose() {
    _sizeNameController.dispose();
    _weightGramController?.dispose();
    _priceController.dispose();
    _stockController.dispose();
    _skuController?.dispose();
    super.dispose();
  }

  Future<void> _saveVariant() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
    });

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final productProvider = Provider.of<ProductProvider>(context, listen: false);

    final sizeName = _sizeNameController.text.trim();
    final weightGramText = _weightGramController?.text.trim() ?? '';
    final int? weightGram = weightGramText.isNotEmpty ? int.tryParse(weightGramText) : null;
    final price = int.parse(_priceController.text.trim());
    final stock = int.parse(_stockController.text.trim());
    final skuText = _skuController?.text.trim() ?? '';
    final String? sku = skuText.isNotEmpty ? skuText : null;

    try {
      await productProvider.createVariant(
        authProvider.token!,
        _product.id,
        sizeName,
        weightGram,
        price,
        stock,
        sku,
        _isAvailable,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Varian berhasil ditambahkan!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menambahkan varian: $e'),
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
      padding: const EdgeInsets.only(bottom: 6.0, top: 12.0),
      child: Text(
        label,
        style: const TextStyle(
          color: Constants.primaryColor,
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
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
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
          borderSide: const BorderSide(color: Constants.primaryColor, width: 1.5),
        ),
        prefixIcon: Icon(icon, color: Constants.primaryColor, size: 18),
      ),
      validator: validator,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_initialized) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: Constants.backgroundColor,
      appBar: AppBar(
        title: const Text('Tambah Varian Baru'),
        backgroundColor: Constants.primaryColor,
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
                    Text(
                      'Produk: ${_product.name}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Constants.textDark,
                      ),
                    ),
                    const Divider(height: 24, thickness: 1),

                    _buildFieldLabel('Nama Ukuran / Varian *'),
                    _buildTextField(
                      controller: _sizeNameController,
                      hintText: 'e.g. Kecil (250g), Sedang, Jumbo (1kg)',
                      icon: Icons.font_download_outlined,
                      validator: (v) => v == null || v.trim().isEmpty ? 'Nama varian tidak boleh kosong' : null,
                    ),

                    _buildFieldLabel('Berat (gram) - Opsional'),
                    _buildTextField(
                      controller: _weightGramController!,
                      hintText: 'e.g. 250, 500, 1000',
                      icon: Icons.scale_outlined,
                      keyboardType: TextInputType.number,
                    ),

                    _buildFieldLabel('Harga (Rupiah) *'),
                    _buildTextField(
                      controller: _priceController,
                      hintText: 'e.g. 15000',
                      icon: Icons.payments_outlined,
                      keyboardType: TextInputType.number,
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Harga tidak boleh kosong';
                        if (int.tryParse(v) == null) return 'Harga harus berupa angka';
                        return null;
                      },
                    ),

                    _buildFieldLabel('Stok *'),
                    _buildTextField(
                      controller: _stockController,
                      hintText: 'e.g. 100',
                      icon: Icons.inventory_2_outlined,
                      keyboardType: TextInputType.number,
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Stok tidak boleh kosong';
                        if (int.tryParse(v) == null) return 'Stok harus berupa angka';
                        return null;
                      },
                    ),

                    _buildFieldLabel('SKU (Kode Unik) - Opsional'),
                    _buildTextField(
                      controller: _skuController!,
                      hintText: 'e.g. SKN-ORI-KCL',
                      icon: Icons.qr_code_scanner_outlined,
                    ),

                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Tersedia untuk dijual',
                          style: TextStyle(fontWeight: FontWeight.bold, color: Constants.textDark),
                        ),
                        Switch(
                          value: _isAvailable,
                          activeThumbColor: Constants.primaryColor,
                          onChanged: (val) {
                            setState(() {
                              _isAvailable = val;
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 30),

                    ElevatedButton(
                      onPressed: _saveVariant,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Constants.primaryColor,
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
                            'Simpan Varian',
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
