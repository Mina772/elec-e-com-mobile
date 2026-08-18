import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../core/admin_theme.dart';
import '../../core/api_client.dart';

/// ---- State ----

class AdminProductQuery {
  const AdminProductQuery({this.search = '', this.page = 1, this.includeInactive = true});

  final String search;
  final int page;
  final bool includeInactive;

  @override
  bool operator ==(Object other) =>
      other is AdminProductQuery &&
      other.search == search &&
      other.page == page &&
      other.includeInactive == includeInactive;

  @override
  int get hashCode => Object.hash(search, page, includeInactive);
}

final adminProductsProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, AdminProductQuery>((ref, q) async {
  return ref.watch(adminApiProvider).get('/admin/products', query: {
    if (q.search.isNotEmpty) 'q': q.search,
    'page': q.page,
    'limit': 20,
  });
});

final adminCategoriesProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>(
  (ref) async {
    final res = await ref
        .watch(adminApiProvider)
        .get('/admin/categories', query: {'all': 'true'});
    return (((res['data'] as Map?)?['categories']) as List? ?? [])
        .map((e) => (e as Map).cast<String, dynamic>())
        .toList();
  },
);

final adminBrandsProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>(
  (ref) async {
    final res = await ref
        .watch(adminApiProvider)
        .get('/admin/brands', query: {'all': 'true'});
    return (((res['data'] as Map?)?['brands']) as List? ?? [])
        .map((e) => (e as Map).cast<String, dynamic>())
        .toList();
  },
);

/// ---- List screen ----

class AdminProductsScreen extends ConsumerStatefulWidget {
  const AdminProductsScreen({super.key});

  @override
  ConsumerState<AdminProductsScreen> createState() => _AdminProductsScreenState();
}

class _AdminProductsScreenState extends ConsumerState<AdminProductsScreen> {
  String _search = '';
  int _page = 1;

  @override
  Widget build(BuildContext context) {
    final query = AdminProductQuery(search: _search, page: _page);
    final productsAsync = ref.watch(adminProductsProvider(query));
    final money = NumberFormat('#,##0');
    return Scaffold(
      appBar: AppBar(title: const Text('Products')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final changed = await Navigator.push<bool>(
            context,
            MaterialPageRoute(builder: (_) => const ProductFormScreen()),
          );
          if (changed == true) ref.invalidate(adminProductsProvider);
        },
        icon: const Icon(Icons.add),
        label: const Text('New product'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search by name, SKU…',
                prefixIcon: Icon(Icons.search),
              ),
              onSubmitted: (v) => setState(() {
                _search = v.trim();
                _page = 1;
              }),
            ),
          ),
          Expanded(
            child: productsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(e is AdminApiException ? e.message : 'Failed to load'),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: () => ref.invalidate(adminProductsProvider(query)),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
              data: (res) {
                final items = (((res['data'] as Map?)?['items']) as List? ?? [])
                    .map((e) => (e as Map).cast<String, dynamic>())
                    .toList();
                final meta = (res['meta'] as Map?)?.cast<String, dynamic>() ?? {};
                final totalPages = (meta['totalPages'] as num?)?.toInt() ?? 1;
                if (items.isEmpty) {
                  return const Center(child: Text('No products found'));
                }
                return Column(
                  children: [
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, i) {
                          final p = items[i];
                          final active = p['isActive'] != false;
                          final stock = (p['stock'] as num?)?.toInt() ?? 0;
                          return Card(
                            child: ListTile(
                              leading: SizedBox(
                                width: 48,
                                height: 48,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: (p['thumbnail'] ?? '').toString().isEmpty
                                      ? const Icon(Icons.devices_other)
                                      : CachedNetworkImage(
                                          imageUrl: p['thumbnail'] as String,
                                          fit: BoxFit.cover,
                                          errorWidget: (_, __, ___) =>
                                              const Icon(Icons.broken_image),
                                        ),
                                ),
                              ),
                              title: Text(
                                '${p['name']}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                'SKU ${p['sku']} · ${money.format((p['price'] as num?) ?? 0)} EGP · stock $stock'
                                '${active ? '' : ' · INACTIVE'}',
                                style: TextStyle(
                                  color: !active
                                      ? AdminColors.danger
                                      : stock <= 5
                                          ? AdminColors.warning
                                          : null,
                                ),
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () async {
                                final changed = await Navigator.push<bool>(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => ProductFormScreen(existing: p),
                                  ),
                                );
                                if (changed == true) {
                                  ref.invalidate(adminProductsProvider);
                                }
                              },
                            ),
                          );
                        },
                      ),
                    ),
                    if (totalPages > 1)
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              onPressed: _page > 1
                                  ? () => setState(() => _page -= 1)
                                  : null,
                              icon: const Icon(Icons.chevron_left),
                            ),
                            Text('Page $_page of $totalPages'),
                            IconButton(
                              onPressed: _page < totalPages
                                  ? () => setState(() => _page += 1)
                                  : null,
                              icon: const Icon(Icons.chevron_right),
                            ),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// ---- Create / edit form ----

class ProductFormScreen extends ConsumerStatefulWidget {
  const ProductFormScreen({super.key, this.existing});

  final Map<String, dynamic>? existing;

  @override
  ConsumerState<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends ConsumerState<ProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: _s('name'));
  late final _sku = TextEditingController(text: _s('sku'));
  late final _price = TextEditingController(text: _s('price'));
  late final _compareAt = TextEditingController(text: _s('compareAtPrice'));
  late final _stock = TextEditingController(text: _s('stock'));
  late final _lowStock = TextEditingController(text: _s('lowStockThreshold'));
  late final _description = TextEditingController(text: _s('description'));
  late final _warranty = TextEditingController(text: _s('warranty'));
  late String? _categoryId = _refId('category');
  late String? _brandId = _refId('brand');
  late bool _isActive = widget.existing?['isActive'] != false;
  late bool _isFeatured = widget.existing?['isFeatured'] == true;
  bool _saving = false;
  final List<XFile> _newImages = [];

  String _s(String key) => widget.existing?[key]?.toString() ?? '';

  String? _refId(String key) {
    final v = widget.existing?[key];
    if (v is Map) return v['_id']?.toString();
    return v?.toString();
  }

  bool get _isEdit => widget.existing != null;

  @override
  void dispose() {
    for (final c in [
      _name, _sku, _price, _compareAt, _stock, _lowStock, _description, _warranty,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickImages() async {
    final picked = await ImagePicker().pickMultiImage(imageQuality: 85);
    if (picked.isNotEmpty) setState(() => _newImages.addAll(picked));
  }

  Future<List<String>> _uploadImages() async {
    if (_newImages.isEmpty) return [];
    final form = FormData();
    for (final img in _newImages) {
      form.files.add(
        MapEntry('images', await MultipartFile.fromFile(img.path, filename: img.name)),
      );
    }
    final res = await ref.read(adminApiProvider).upload('/uploads/images', form);
    return ((res['data'] as Map)['files'] as List? ?? [])
        .map((e) => '${(e as Map)['url']}')
        .toList();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final uploaded = await _uploadImages();
      final body = <String, dynamic>{
        'name': _name.text.trim(),
        'sku': _sku.text.trim(),
        'price': double.parse(_price.text),
        if (_compareAt.text.trim().isNotEmpty)
          'compareAtPrice': double.parse(_compareAt.text),
        'stock': int.parse(_stock.text),
        if (_lowStock.text.trim().isNotEmpty)
          'lowStockThreshold': int.parse(_lowStock.text),
        'description': _description.text.trim(),
        if (_warranty.text.trim().isNotEmpty) 'warranty': _warranty.text.trim(),
        if (_categoryId != null) 'category': _categoryId,
        if (_brandId != null) 'brand': _brandId,
        'isActive': _isActive,
        'isFeatured': _isFeatured,
        if (uploaded.isNotEmpty)
          'images': [
            ...(widget.existing?['images'] as List? ?? []).map((e) => e.toString()),
            ...uploaded,
          ],
      };
      final api = ref.read(adminApiProvider);
      if (_isEdit) {
        await api.patch('/admin/products/${widget.existing!['_id']}', body: body);
      } else {
        await api.post('/admin/products', body: body);
      }
      if (mounted) Navigator.pop(context, true);
    } on AdminApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AdminColors.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete product?'),
        content: const Text('This deactivates the product (soft delete).'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AdminColors.danger),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref
          .read(adminApiProvider)
          .delete('/admin/products/${widget.existing!['_id']}');
      if (mounted) Navigator.pop(context, true);
    } on AdminApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(adminCategoriesProvider).valueOrNull ?? [];
    final brands = ref.watch(adminBrandsProvider).valueOrNull ?? [];
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit product' : 'New product'),
        actions: [
          if (_isEdit)
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Name'),
              validator: _required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _sku,
              decoration: const InputDecoration(labelText: 'SKU'),
              validator: _required,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _price,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Price (EGP)'),
                    validator: _number,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _compareAt,
                    keyboardType: TextInputType.number,
                    decoration:
                        const InputDecoration(labelText: 'Compare-at (optional)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _stock,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Stock'),
                    validator: _number,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _lowStock,
                    keyboardType: TextInputType.number,
                    decoration:
                        const InputDecoration(labelText: 'Low-stock threshold'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _categoryId,
              decoration: const InputDecoration(labelText: 'Category'),
              items: categories
                  .map(
                    (c) => DropdownMenuItem(
                      value: c['_id'].toString(),
                      child: Text('${c['name']}'),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() => _categoryId = v),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _brandId,
              decoration: const InputDecoration(labelText: 'Brand'),
              items: brands
                  .map(
                    (b) => DropdownMenuItem(
                      value: b['_id'].toString(),
                      child: Text('${b['name']}'),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() => _brandId = v),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _description,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Description'),
              validator: _required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _warranty,
              decoration: const InputDecoration(labelText: 'Warranty (optional)'),
            ),
            SwitchListTile(
              title: const Text('Active (visible in store)'),
              value: _isActive,
              onChanged: (v) => setState(() => _isActive = v),
            ),
            SwitchListTile(
              title: const Text('Featured on home page'),
              value: _isFeatured,
              onChanged: (v) => setState(() => _isFeatured = v),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _pickImages,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: Text(
                _newImages.isEmpty
                    ? 'Add images'
                    : '${_newImages.length} image(s) selected',
              ),
            ),
            if (_newImages.isNotEmpty)
              SizedBox(
                height: 80,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.only(top: 8),
                  itemCount: _newImages.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) => ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(
                      File(_newImages[i].path),
                      width: 72,
                      height: 72,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : Text(_isEdit ? 'Save changes' : 'Create product'),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  String? _required(String? v) => v == null || v.trim().isEmpty ? 'Required' : null;

  String? _number(String? v) =>
      v == null || double.tryParse(v) == null ? 'Enter a number' : null;
}
