import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/admin_theme.dart';
import '../../core/api_client.dart';

/// ---- Providers ----

final catalogCategoriesProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final res = await ref
      .watch(adminApiProvider)
      .get('/admin/categories', query: {'all': 'true'});
  return (((res['data'] as Map?)?['categories']) as List? ?? [])
      .map((e) => (e as Map).cast<String, dynamic>())
      .toList();
});

final catalogBrandsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final res = await ref
      .watch(adminApiProvider)
      .get('/admin/brands', query: {'all': 'true'});
  return (((res['data'] as Map?)?['brands']) as List? ?? [])
      .map((e) => (e as Map).cast<String, dynamic>())
      .toList();
});

final catalogBannersProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final res = await ref.watch(adminApiProvider).get('/admin/banners');
  return (((res['data'] as Map?)?['banners']) as List? ?? [])
      .map((e) => (e as Map).cast<String, dynamic>())
      .toList();
});

/// ---- Screen with 3 tabs: Categories / Brands / Banners ----

class AdminCatalogScreen extends ConsumerWidget {
  const AdminCatalogScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Catalog'),
          bottom: const TabBar(tabs: [
            Tab(text: 'Categories'),
            Tab(text: 'Brands'),
            Tab(text: 'Banners'),
          ]),
        ),
        body: const TabBarView(children: [
          _EntityList(kind: _Kind.category),
          _EntityList(kind: _Kind.brand),
          _EntityList(kind: _Kind.banner),
        ]),
      ),
    );
  }
}

enum _Kind { category, brand, banner }

extension on _Kind {
  String get label => switch (this) {
        _Kind.category => 'Category',
        _Kind.brand => 'Brand',
        _Kind.banner => 'Banner',
      };
  String get path => switch (this) {
        _Kind.category => '/admin/categories',
        _Kind.brand => '/admin/brands',
        _Kind.banner => '/admin/banners',
      };
}

class _EntityList extends ConsumerWidget {
  const _EntityList({required this.kind});

  final _Kind kind;

  AutoDisposeFutureProvider<List<Map<String, dynamic>>> get _provider =>
      switch (kind) {
        _Kind.category => catalogCategoriesProvider,
        _Kind.brand => catalogBrandsProvider,
        _Kind.banner => catalogBannersProvider,
      };

  Future<void> _delete(
      BuildContext context, WidgetRef ref, Map<String, dynamic> item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete ${kind.label.toLowerCase()}?'),
        content: Text('“${item['name'] ?? item['title']}” will be removed.'),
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
      await ref.read(adminApiProvider).delete('${kind.path}/${item['_id']}');
      ref.invalidate(_provider);
    } on AdminApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AdminColors.danger),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final itemsAsync = ref.watch(_provider);
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        heroTag: 'fab-${kind.name}',
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => _EntityForm(kind: kind, provider: _provider),
        ),
        child: const Icon(Icons.add),
      ),
      body: itemsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Text(e is AdminApiException ? e.message : 'Failed to load'),
        ),
        data: (items) {
          if (items.isEmpty) {
            return Center(child: Text('No ${kind.label.toLowerCase()}s yet'));
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(_provider),
            child: ListView.separated(
              padding: const EdgeInsets.all(12),
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final item = items[i];
                final image = item['image'] ?? item['logo'];
                final active = item['isActive'] != false;
                return Card(
                  child: ListTile(
                    leading: image != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: CachedNetworkImage(
                              imageUrl: '$image',
                              width: 44,
                              height: 44,
                              fit: BoxFit.cover,
                              errorWidget: (_, __, ___) =>
                                  const Icon(Icons.broken_image_outlined),
                            ),
                          )
                        : const Icon(Icons.category_outlined),
                    title: Text('${item['name'] ?? item['title'] ?? ''}'),
                    subtitle: Text(
                      active ? 'Active' : 'Hidden',
                      style: TextStyle(
                        color: active ? AdminColors.success : AdminColors.danger,
                        fontSize: 12,
                      ),
                    ),
                    trailing: PopupMenuButton<String>(
                      onSelected: (a) {
                        if (a == 'edit') {
                          showModalBottomSheet<void>(
                            context: context,
                            isScrollControlled: true,
                            builder: (_) => _EntityForm(
                              kind: kind,
                              provider: _provider,
                              existing: item,
                            ),
                          );
                        }
                        if (a == 'delete') _delete(context, ref, item);
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('Edit')),
                        PopupMenuItem(value: 'delete', child: Text('Delete')),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _EntityForm extends ConsumerStatefulWidget {
  const _EntityForm({required this.kind, required this.provider, this.existing});

  final _Kind kind;
  final AutoDisposeFutureProvider<List<Map<String, dynamic>>> provider;
  final Map<String, dynamic>? existing;

  @override
  ConsumerState<_EntityForm> createState() => _EntityFormState();
}

class _EntityFormState extends ConsumerState<_EntityForm> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(
      text: '${widget.existing?['name'] ?? widget.existing?['title'] ?? ''}');
  late final _description = TextEditingController(
      text:
          '${widget.existing?['description'] ?? widget.existing?['subtitle'] ?? ''}');
  late final _image = TextEditingController(
      text: '${widget.existing?['image'] ?? widget.existing?['logo'] ?? ''}');
  late final _link =
      TextEditingController(text: '${widget.existing?['target'] ?? ''}');
  late final _sortOrder =
      TextEditingController(text: '${widget.existing?['sortOrder'] ?? 0}');
  late bool _active = widget.existing?['isActive'] != false;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _image.dispose();
    _link.dispose();
    _sortOrder.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final isBanner = widget.kind == _Kind.banner;
    final body = <String, dynamic>{
      if (isBanner) 'title': _name.text.trim() else 'name': _name.text.trim(),
      if (_description.text.trim().isNotEmpty)
        (isBanner ? 'subtitle' : 'description'): _description.text.trim(),
      if (_image.text.trim().isNotEmpty)
        (widget.kind == _Kind.brand ? 'logo' : 'image'): _image.text.trim(),
      if (isBanner && _link.text.trim().isNotEmpty)
        'target': _link.text.trim(),
      'sortOrder': int.tryParse(_sortOrder.text) ?? 0,
      'isActive': _active,
    };
    try {
      final api = ref.read(adminApiProvider);
      if (widget.existing != null) {
        await api.patch('${widget.kind.path}/${widget.existing!['_id']}',
            body: body);
      } else {
        await api.post(widget.kind.path, body: body);
      }
      ref.invalidate(widget.provider);
      if (mounted) Navigator.pop(context);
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

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.existing == null
                  ? 'New ${widget.kind.label}'
                  : 'Edit ${widget.kind.label}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _name,
              decoration: InputDecoration(
                labelText:
                    widget.kind == _Kind.banner ? 'Title' : 'Name',
              ),
              validator: (v) =>
                  (v == null || v.trim().length < 2) ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _description,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _image,
              decoration: InputDecoration(
                labelText:
                    widget.kind == _Kind.brand ? 'Logo URL' : 'Image URL',
              ),
            ),
            if (widget.kind == _Kind.banner) ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _link,
                decoration: const InputDecoration(
                  labelText: 'Target (product:<slug> / category:<slug> / url:<https://…>)',
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextFormField(
              controller: _sortOrder,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Sort order'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Active / visible'),
              value: _active,
              onChanged: (v) => setState(() => _active = v),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
