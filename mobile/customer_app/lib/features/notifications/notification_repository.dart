import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/models.dart';
import '../../core/providers/core_providers.dart';

class NotificationRepository {
  NotificationRepository(this._ref);

  final Ref _ref;

  Future<Paged<AppNotification>> list({int page = 1}) async {
    final res = await _ref
        .read(apiClientProvider)
        .get<Map<String, dynamic>>('/notifications', query: {'page': page});
    return Paged.fromEnvelope(res, AppNotification.fromJson);
  }

  Future<void> markRead(String id) async {
    await _ref.read(apiClientProvider).post('/notifications/$id/read');
  }

  Future<void> markAllRead() async {
    await _ref.read(apiClientProvider).post('/notifications/read-all');
  }
}

final notificationRepositoryProvider =
    Provider<NotificationRepository>((ref) => NotificationRepository(ref));

final notificationsProvider = FutureProvider.autoDispose<Paged<AppNotification>>(
  (ref) => ref.watch(notificationRepositoryProvider).list(),
);
