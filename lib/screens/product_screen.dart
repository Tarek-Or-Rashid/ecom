import 'package:flutter/material.dart';
import 'package:ovoride/api/api_response.dart';
import 'package:ovoride/service/product_service.dart';
import 'package:ovoride/service/category_service.dart';
import '../models/product.dart';
import '../models/category.dart';
import '../utils/shared_prefs_helper.dart';

class ProductScreen extends StatefulWidget {
  const ProductScreen({super.key});

  @override
  State<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends State<ProductScreen> {
  final ProductService _service = ProductService();
  final CategoryService _categoryService = CategoryService();
  List<Product> _products = [];
  List<Category> _categories = [];
  bool _loading = true;
  bool _loadingCategories = true;

  String? _token;
  final _nameController = TextEditingController();
  final _priceController = TextEditingController();
  int? _editingId;
  int? _selectedCategoryId;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    await _loadCategories();
    await _loadProducts();
  }

  Future<void> _loadCategories() async {
    setState(() => _loadingCategories = true);
    _token = await SharedPrefsHelper.getToken();
    
    if (_token == null || _token!.isEmpty) {
      if (mounted) {
        setState(() => _loadingCategories = false);
      }
      return;
    }

    try {
      final res = await _categoryService.getCategories(_token!);
      
      if (mounted) {
        setState(() {
          _loadingCategories = false;
          _categories = res.data ?? []; // Handle null safely
        });

        print('Categories loaded: ${_categories.length}');
        for (var cat in _categories) {
          print('Category ID: ${cat.id}, Name: ${cat.name}');
        }
        
        // Set default category to first one if available
        if (_categories.isNotEmpty && _selectedCategoryId == null) {
          _selectedCategoryId = _categories.first.id;
          print('Default category set to: $_selectedCategoryId');
        }

        if (res.error != null) {
          print('Error loading categories: ${res.error}');
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error loading categories: ${res.error!}')),
          );
        } else if (_categories.isEmpty) {
          print('No categories found - user needs to create categories first');
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No categories found. Please create a category first.'),
              backgroundColor: Colors.orange,
              duration: Duration(seconds: 4),
            ),
          );
        }
      }
    } catch (e) {
      print('Exception loading categories: $e');
      if (mounted) {
        setState(() {
          _loadingCategories = false;
          _categories = [];
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading categories: $e')),
        );
      }
    }
  }

  Future<void> _loadProducts() async {
    setState(() => _loading = true);
    _token = await SharedPrefsHelper.getToken();
    
    if (_token == null || _token!.isEmpty) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('User not logged in or token expired')),
        );
      }
      return;
    }

    final res = await _service.getProducts(_token!);
    
    if (mounted) {
      setState(() {
        _loading = false;
        _products = res.data ?? [];
      });

      // Debug: Print product count
      print('Products loaded: ${_products.length}');
      
      if (res.error != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res.error!)),
        );
      } else if (_products.isEmpty) {
        print('No products found in response');
      }
    }
  }

  // Show Product Details (Read-only)
  Future<void> _showProduct(Product product) async {
    await showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Product Details',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (product.image != null && product.image!.isNotEmpty)
                Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      product.image!,
                      height: 150,
                      width: 150,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          const Icon(Icons.broken_image, size: 100),
                    ),
                  ),
                ),
              if (product.image != null && product.image!.isNotEmpty)
                const SizedBox(height: 16),
              _buildDetailRow('ID', product.id.toString()),
              const SizedBox(height: 12),
              _buildDetailRow('Product Name', product.name),
              const SizedBox(height: 12),
              _buildDetailRow('Price', product.price),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: Colors.grey,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  // Add/Edit Product Form
  Future<void> _openForm({Product? product}) async {
    _editingId = product?.id;
    _nameController.text = product?.name ?? '';
    _priceController.text = product?.price ?? '';
    
    // Set initial category
    if (product != null) {
      // Try to get category from product if available
      _selectedCategoryId = _categories.isNotEmpty ? _categories.first.id : null;
    } else if (_selectedCategoryId == null && _categories.isNotEmpty) {
      _selectedCategoryId = _categories.first.id;
    }

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            return Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
                left: 16,
                right: 16,
                top: 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      product == null ? 'Add Product' : 'Edit Product',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Product Name',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.inventory_2_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _priceController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Price',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.attach_money),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_categories.isNotEmpty)
                      DropdownButtonFormField<int>(
                        value: _selectedCategoryId,
                        decoration: const InputDecoration(
                          labelText: 'Category',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.category),
                        ),
                        items: _categories.map((category) {
                          return DropdownMenuItem<int>(
                            value: category.id,
                            child: Text(category.name),
                          );
                        }).toList(),
                        onChanged: (value) {
                          setModalState(() {
                            _selectedCategoryId = value;
                          });
                          setState(() {
                            _selectedCategoryId = value;
                          });
                        },
                        hint: const Text('Select Category'),
                      )
                    else
                      const Padding(
                        padding: EdgeInsets.all(8.0),
                        child: Text(
                          'No categories available. Please create categories first.',
                          style: TextStyle(color: Colors.red),
                        ),
                      ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.pop(ctx);
                              _saveProduct();
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            child: const Text('Save'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _saveProduct() async {
    final name = _nameController.text.trim();
    final price = _priceController.text.trim();
    
    if (name.isEmpty || price.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Product name and price cannot be empty')),
        );
      }
      return;
    }

    if (_selectedCategoryId == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please select a category'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    setState(() => _loading = true);
    _token = await SharedPrefsHelper.getToken();
    
    if (_token == null || _token!.isEmpty) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('User not logged in or token expired')),
        );
      }
      return;
    }

    ApiResponse<Product> res;
    if (_editingId == null) {
      res = await _service.createProduct(_token!, name, price, _selectedCategoryId!);
    } else {
      res = await _service.updateProduct(_token!, _editingId!, name, price, _selectedCategoryId!);
    }

    if (mounted) {
      setState(() => _loading = false);
      
      if (res.error != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res.error!),
            backgroundColor: Colors.red,
          ),
        );
      } else {
        // Store the message before clearing _editingId
        final isNewProduct = _editingId == null;
        
        _nameController.clear();
        _priceController.clear();
        _editingId = null;
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isNewProduct 
                ? 'Product created successfully!' 
                : 'Product updated successfully!'
            ),
            backgroundColor: Colors.green,
          ),
        );
        await _loadProducts();
      }
    }
  }

  Future<void> _confirmDelete(int id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete Product'),
        content: const Text('Are you sure you want to delete this product?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    
    if (ok != true) return;

    setState(() => _loading = true);
    _token = await SharedPrefsHelper.getToken();
    
    if (_token == null || _token!.isEmpty) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('User not logged in or token expired')),
        );
      }
      return;
    }

    final res = await _service.deleteProduct(_token!, id);
    
    if (mounted) {
      setState(() => _loading = false);
      
      if (res.error != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res.error!)),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Product deleted successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        await _loadProducts();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        return true;
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Products'),
          centerTitle: true,
          elevation: 2,
          backgroundColor: Colors.green,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () {
              Navigator.pop(context);
            },
          ),
          actions: [
            IconButton(
              onPressed: _loadProducts,
              icon: const Icon(Icons.refresh),
              tooltip: 'Refresh',
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: () => _openForm(),
          backgroundColor: Colors.green,
          child: const Icon(Icons.add),
        ),
        body: _loading
            ? const Center(
                child: CircularProgressIndicator(
                  color: Colors.green,
                  strokeWidth: 3,
                ),
              )
            : RefreshIndicator(
                onRefresh: _loadProducts,
                child: _products.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: const [
                          SizedBox(height: 60),
                          Center(
                            child: Text(
                              'No products yet.\nTap + to create a new one.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.black54,
                              ),
                            ),
                          ),
                        ],
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: _products.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, i) {
                          final p = _products[i];
                          return Card(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            elevation: 3,
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              leading: p.image != null && p.image!.isNotEmpty
                                  ? CircleAvatar(
                                      backgroundImage: NetworkImage(p.image!),
                                    )
                                  : const CircleAvatar(
                                      child: Icon(
                                        Icons.inventory_2_outlined,
                                        size: 24,
                                      ),
                                    ),
                              title: Text(
                                p.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w500,
                                  fontSize: 16,
                                ),
                              ),
                              subtitle: Text(
                                'Price: ${p.price}',
                                style: const TextStyle(
                                  color: Colors.green,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(
                                      Icons.visibility,
                                      color: Colors.green,
                                    ),
                                    onPressed: () => _showProduct(p),
                                    tooltip: 'View',
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.edit,
                                      color: Colors.blue,
                                    ),
                                    onPressed: () => _openForm(product: p),
                                    tooltip: 'Edit',
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.delete,
                                      color: Colors.red,
                                    ),
                                    onPressed: () => _confirmDelete(p.id),
                                    tooltip: 'Delete',
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    super.dispose();
  }
}