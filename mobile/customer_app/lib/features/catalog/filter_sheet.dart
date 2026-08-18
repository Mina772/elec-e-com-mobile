import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import 'catalog_repository.dart';

/// Bottom-sheet with the full server-side filter set.
Future<ProductFilter?> showFilterSheet(
  BuildContext context,
  WidgetRef ref,
  ProductFilter current,
) {
  return showModalBottomSheet<ProductFilter>(
    context: context,
    isScrollControlled: true,
    builder: (context) => _FilterSheet(current: current),
  );
}

class _FilterSheet extends ConsumerStatefulWidget {
  const _FilterSheet({required this.current});

  final ProductFilter current;

  @override
  ConsumerState<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends ConsumerState<_FilterSheet> {
  late String? _brand = widget.current.brand;
  late RangeValues _price = RangeValues(
    widget.current.minPrice ?? 0,
    widget.current.maxPrice ?? 100000,
  );
  late double? _minRating = widget.current.minRating;
  late bool _inStock = widget.current.inStock ?? false;
  late bool _onSale = widget.current.onSale ?? false;
  late String? _ram = widget.current.ram;
  late String? _storage = widget.current.storage;
  late String? _color = widget.current.color;
  late String? _os = widget.current.os;
  late String? _connectivity = widget.current.connectivity;

  static const _ramOptions = ['4GB', '8GB', '16GB', '32GB', '64GB'];
  static const _storageOptions = ['128GB', '256GB', '512GB', '1TB', '2TB'];
  static const _colorOptions = ['Black', 'White', 'Silver', 'Blue', 'Titanium'];
  static const _osOptions = ['iOS', 'Android', 'Windows', 'macOS'];
  static const _connectivityOptions = ['WiFi', 'Bluetooth', '5G', 'USB-C'];

  @override
  Widget build(BuildContext context) {
    final brands = ref.watch(brandsProvider).valueOrNull ?? const [];
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      builder: (context, scrollController) => Column(
        children: [
          Expanded(
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                Text('Filters', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: AppSpacing.md),
                _sectionTitle('Brand'),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: brands
                      .map(
                        (b) => FilterChip(
                          label: Text(b.name),
                          selected: _brand == b.slug,
                          onSelected: (sel) =>
                              setState(() => _brand = sel ? b.slug : null),
                        ),
                      )
                      .toList(),
                ),
                _sectionTitle('Price range (EGP)'),
                RangeSlider(
                  values: _price,
                  min: 0,
                  max: 100000,
                  divisions: 100,
                  labels: RangeLabels(
                    _price.start.round().toString(),
                    _price.end.round().toString(),
                  ),
                  onChanged: (v) => setState(() => _price = v),
                ),
                _sectionTitle('Minimum rating'),
                Wrap(
                  spacing: AppSpacing.sm,
                  children: [4.5, 4.0, 3.0]
                      .map(
                        (r) => FilterChip(
                          avatar: const Icon(Icons.star, size: 16),
                          label: Text('$r+'),
                          selected: _minRating == r,
                          onSelected: (sel) =>
                              setState(() => _minRating = sel ? r : null),
                        ),
                      )
                      .toList(),
                ),
                _sectionTitle('Availability & deals'),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('In stock only'),
                  value: _inStock,
                  onChanged: (v) => setState(() => _inStock = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('On sale only'),
                  value: _onSale,
                  onChanged: (v) => setState(() => _onSale = v),
                ),
                _chipGroup('RAM', _ramOptions, _ram, (v) => setState(() => _ram = v)),
                _chipGroup('Storage', _storageOptions, _storage,
                    (v) => setState(() => _storage = v)),
                _chipGroup('Color', _colorOptions, _color,
                    (v) => setState(() => _color = v)),
                _chipGroup(
                    'Operating system', _osOptions, _os, (v) => setState(() => _os = v)),
                _chipGroup('Connectivity', _connectivityOptions, _connectivity,
                    (v) => setState(() => _connectivity = v)),
                const SizedBox(height: 80),
              ],
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(
                        context,
                        widget.current.copyWith(clearRefinements: true),
                      ),
                      child: const Text('Reset'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: () => Navigator.pop(
                        context,
                        ProductFilter(
                          search: widget.current.search,
                          category: widget.current.category,
                          sort: widget.current.sort,
                          brand: _brand,
                          minPrice: _price.start > 0 ? _price.start : null,
                          maxPrice: _price.end < 100000 ? _price.end : null,
                          minRating: _minRating,
                          inStock: _inStock ? true : null,
                          onSale: _onSale ? true : null,
                          ram: _ram,
                          storage: _storage,
                          color: _color,
                          os: _os,
                          connectivity: _connectivity,
                        ),
                      ),
                      child: const Text('Apply filters'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) => Padding(
        padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.sm),
        child: Text(title, style: Theme.of(context).textTheme.titleSmall),
      );

  Widget _chipGroup(
    String title,
    List<String> options,
    String? selected,
    ValueChanged<String?> onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(title),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: options
              .map(
                (o) => FilterChip(
                  label: Text(o),
                  selected: selected == o,
                  onSelected: (sel) => onChanged(sel ? o : null),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}
