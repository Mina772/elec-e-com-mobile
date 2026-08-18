import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/admin_theme.dart';
import '../../core/api_client.dart';

final adminCouponsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final res = await ref
      .watch(adminApiProvider)
      .get('/admin/coupons', query: {'limit': 100});
  return (((res['data'] as Map?)?['items']) as List? ?? [])
      .map((e) => (e as Map).cast<String, dynamic>())
      .toList();
});

class AdminCouponsScreen extends ConsumerWidget {
  const AdminCouponsScreen({super.key});

  Future<void> _delete(
      BuildContext context, WidgetRef ref, Map<String, dynamic> coupon) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete coupon?'),
        content: Text('Coupon ${coupon['code']} will be removed.'),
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
    if (ok != true) return;
    try {
      await ref.read(adminApiProvider).delete('/admin/coupons/${coupon['_id']}');
      ref.invalidate(adminCouponsProvider);
    } on AdminApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AdminColors.danger),
        );
      }
    }
  }

  Future<void> _toggleActive(
      BuildContext context, WidgetRef ref, Map<String, dynamic> coupon) async {
    try {
      await ref.read(adminApiProvider).patch(
        '/admin/coupons/${coupon['_id']}',
        body: {'isActive': coupon['isActive'] == false},
      );
      ref.invalidate(adminCouponsProvider);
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
    final couponsAsync = ref.watch(adminCouponsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Coupons')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => const CouponForm(),
        ),
        child: const Icon(Icons.add),
      ),
      body: couponsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Text(e is AdminApiException ? e.message : 'Failed to load'),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const Center(child: Text('No coupons yet'));
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(adminCouponsProvider),
            child: ListView.separated(
              padding: const EdgeInsets.all(12),
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final c = items[i];
                final active = c['isActive'] != false;
                final isPercent = c['type'] == 'percentage';
                final expiry = c['expiresAt'] != null
                    ? DateFormat('y-MM-dd')
                        .format(DateTime.tryParse('${c['expiresAt']}') ??
                            DateTime.now())
                    : 'no expiry';
                return Card(
                  child: ListTile(
                    leading: Icon(
                      Icons.local_offer_outlined,
                      color: active ? AdminColors.success : AdminColors.danger,
                    ),
                    title: Text(
                      '${c['code']} — '
                      '${isPercent ? '${c['value']}%' : '${c['value']} EGP'}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      'used ${c['usedCount'] ?? 0}'
                      '${c['usageLimit'] != null ? '/${c['usageLimit']}' : ''}'
                      ' · min ${c['minOrderAmount'] ?? 0} EGP · $expiry'
                      '${active ? '' : ' · INACTIVE'}',
                    ),
                    trailing: PopupMenuButton<String>(
                      onSelected: (a) {
                        if (a == 'edit') {
                          showModalBottomSheet<void>(
                            context: context,
                            isScrollControlled: true,
                            builder: (_) => CouponForm(existing: c),
                          );
                        }
                        if (a == 'toggle') _toggleActive(context, ref, c);
                        if (a == 'delete') _delete(context, ref, c);
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 'edit', child: Text('Edit')),
                        PopupMenuItem(
                          value: 'toggle',
                          child: Text(active ? 'Deactivate' : 'Activate'),
                        ),
                        const PopupMenuItem(
                            value: 'delete', child: Text('Delete')),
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

class CouponForm extends ConsumerStatefulWidget {
  const CouponForm({super.key, this.existing});

  final Map<String, dynamic>? existing;

  @override
  ConsumerState<CouponForm> createState() => _CouponFormState();
}

class _CouponFormState extends ConsumerState<CouponForm> {
  final _formKey = GlobalKey<FormState>();
  late final _code =
      TextEditingController(text: '${widget.existing?['code'] ?? ''}');
  late final _value =
      TextEditingController(text: '${widget.existing?['value'] ?? ''}');
  late final _minOrder = TextEditingController(
      text: '${widget.existing?['minOrderAmount'] ?? ''}');
  late final _maxDiscount =
      TextEditingController(text: '${widget.existing?['maxDiscount'] ?? ''}');
  late final _usageLimit =
      TextEditingController(text: '${widget.existing?['usageLimit'] ?? ''}');
  late final _perUserLimit =
      TextEditingController(text: '${widget.existing?['perUserLimit'] ?? 1}');
  late String _type = '${widget.existing?['type'] ?? 'percentage'}';
  late DateTime? _expiresAt = widget.existing?['expiresAt'] != null
      ? DateTime.tryParse('${widget.existing!['expiresAt']}')
      : null;
  bool _saving = false;

  @override
  void dispose() {
    _code.dispose();
    _value.dispose();
    _minOrder.dispose();
    _maxDiscount.dispose();
    _usageLimit.dispose();
    _perUserLimit.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final body = <String, dynamic>{
      'code': _code.text.trim().toUpperCase(),
      'type': _type,
      'value': num.tryParse(_value.text) ?? 0,
      if (_minOrder.text.isNotEmpty)
        'minOrderAmount': num.tryParse(_minOrder.text),
      if (_maxDiscount.text.isNotEmpty)
        'maxDiscount': num.tryParse(_maxDiscount.text),
      if (_usageLimit.text.isNotEmpty)
        'usageLimit': int.tryParse(_usageLimit.text),
      if (_perUserLimit.text.isNotEmpty)
        'perUserLimit': int.tryParse(_perUserLimit.text),
      if (_expiresAt != null) 'expiresAt': _expiresAt!.toIso8601String(),
    };
    try {
      final api = ref.read(adminApiProvider);
      if (widget.existing != null) {
        await api.patch('/admin/coupons/${widget.existing!['_id']}', body: body);
      } else {
        await api.post('/admin/coupons', body: body);
      }
      ref.invalidate(adminCouponsProvider);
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
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.existing == null ? 'New coupon' : 'Edit coupon',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _code,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(labelText: 'Code'),
                validator: (v) =>
                    (v == null || v.trim().length < 2) ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _type,
                decoration: const InputDecoration(labelText: 'Type'),
                items: const [
                  DropdownMenuItem(
                      value: 'percentage', child: Text('Percentage %')),
                  DropdownMenuItem(value: 'fixed', child: Text('Fixed EGP')),
                ],
                onChanged: (v) => setState(() => _type = v ?? 'percentage'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _value,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Value'),
                validator: (v) =>
                    (num.tryParse(v ?? '') == null) ? 'Enter a number' : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _minOrder,
                      keyboardType: TextInputType.number,
                      decoration:
                          const InputDecoration(labelText: 'Min order (EGP)'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _maxDiscount,
                      keyboardType: TextInputType.number,
                      decoration:
                          const InputDecoration(labelText: 'Max discount'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _usageLimit,
                      keyboardType: TextInputType.number,
                      decoration:
                          const InputDecoration(labelText: 'Usage limit'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _perUserLimit,
                      keyboardType: TextInputType.number,
                      decoration:
                          const InputDecoration(labelText: 'Per-user limit'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  _expiresAt == null
                      ? 'No expiry date'
                      : 'Expires: ${DateFormat('y-MM-dd').format(_expiresAt!)}',
                ),
                trailing: TextButton(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _expiresAt ??
                          DateTime.now().add(const Duration(days: 30)),
                      firstDate: DateTime.now(),
                      lastDate:
                          DateTime.now().add(const Duration(days: 365 * 3)),
                    );
                    if (picked != null) setState(() => _expiresAt = picked);
                  },
                  child: const Text('Pick date'),
                ),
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
      ),
    );
  }
}
