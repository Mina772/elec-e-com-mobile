import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/admin_theme.dart';
import '../../core/api_client.dart';

final adminReviewsProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String?>((ref, status) async {
  final res = await ref.watch(adminApiProvider).get('/admin/reviews', query: {
    if (status != null) 'status': status,
    'limit': 50,
  });
  return (((res['data'] as Map?)?['items']) as List? ?? [])
      .map((e) => (e as Map).cast<String, dynamic>())
      .toList();
});

class AdminReviewsScreen extends ConsumerStatefulWidget {
  const AdminReviewsScreen({super.key});

  @override
  ConsumerState<AdminReviewsScreen> createState() => _AdminReviewsScreenState();
}

class _AdminReviewsScreenState extends ConsumerState<AdminReviewsScreen> {
  String? _status = 'pending';

  Future<void> _moderate(Map<String, dynamic> review, String status) async {
    try {
      await ref.read(adminApiProvider).patch(
        '/admin/reviews/${review['_id']}/moderate',
        body: {'status': status},
      );
      ref.invalidate(adminReviewsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Review $status')));
      }
    } on AdminApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AdminColors.danger),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final reviewsAsync = ref.watch(adminReviewsProvider(_status));
    return Scaffold(
      appBar: AppBar(title: const Text('Review moderation')),
      body: Column(
        children: [
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.all(8),
              children: [null, 'pending', 'approved', 'rejected']
                  .map(
                    (s) => Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: FilterChip(
                        label: Text(s ?? 'All'),
                        selected: _status == s,
                        onSelected: (_) => setState(() => _status = s),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          Expanded(
            child: reviewsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Text(e is AdminApiException ? e.message : 'Failed to load'),
              ),
              data: (items) {
                if (items.isEmpty) {
                  return const Center(child: Text('No reviews in this queue'));
                }
                return RefreshIndicator(
                  onRefresh: () async =>
                      ref.invalidate(adminReviewsProvider(_status)),
                  child: ListView.separated(
                    padding: const EdgeInsets.all(12),
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final r = items[i];
                      final user = (r['user'] as Map?)?.cast<String, dynamic>();
                      final product =
                          (r['product'] as Map?)?.cast<String, dynamic>();
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  ...List.generate(
                                    5,
                                    (star) => Icon(
                                      star < ((r['rating'] as num?) ?? 0)
                                          ? Icons.star
                                          : Icons.star_border,
                                      size: 16,
                                      color: Colors.amber,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '${product?['name'] ?? ''}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              if ((r['title'] ?? '').toString().isNotEmpty)
                                Text(
                                  '${r['title']}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600),
                                ),
                              Text('${r['comment'] ?? ''}'),
                              const SizedBox(height: 6),
                              Text(
                                '${user?['name'] ?? 'User'} · ${r['status']}'
                                '${r['verifiedPurchase'] == true ? ' · verified purchase' : ''}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  if (r['status'] != 'approved')
                                    FilledButton.tonal(
                                      onPressed: () => _moderate(r, 'approved'),
                                      child: const Text('Approve'),
                                    ),
                                  const SizedBox(width: 8),
                                  if (r['status'] != 'rejected')
                                    OutlinedButton(
                                      onPressed: () => _moderate(r, 'rejected'),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AdminColors.danger,
                                      ),
                                      child: const Text('Reject'),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
