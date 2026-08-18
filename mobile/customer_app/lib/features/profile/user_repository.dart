import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/models.dart';
import '../../core/providers/core_providers.dart';

class UserRepository {
  UserRepository(this._ref);

  final Ref _ref;

  Future<AppUser> updateProfile({String? name, String? phone}) async {
    final res = await _ref.read(apiClientProvider).patch<Map<String, dynamic>>(
      '/users/me',
      body: {
        if (name != null) 'name': name,
        if (phone != null) 'phone': phone,
      },
    );
    return AppUser.fromJson((res['data'] as Map).cast<String, dynamic>());
  }

  Future<List<Address>> addresses() async {
    final res = await _ref
        .read(apiClientProvider)
        .get<Map<String, dynamic>>('/users/me/addresses');
    final data = res['data'];
    final list =
        data is Map ? (data['addresses'] as List? ?? []) : (data as List? ?? []);
    return list
        .map((a) => Address.fromJson((a as Map).cast<String, dynamic>()))
        .toList();
  }

  Future<void> addAddress(Address address) async {
    await _ref
        .read(apiClientProvider)
        .post('/users/me/addresses', body: address.toJson());
  }

  Future<void> updateAddress(String id, Address address) async {
    await _ref
        .read(apiClientProvider)
        .patch('/users/me/addresses/$id', body: address.toJson());
  }

  Future<void> deleteAddress(String id) async {
    await _ref.read(apiClientProvider).delete('/users/me/addresses/$id');
  }
}

final userRepositoryProvider = Provider<UserRepository>((ref) => UserRepository(ref));

final addressesProvider = FutureProvider.autoDispose<List<Address>>(
  (ref) => ref.watch(userRepositoryProvider).addresses(),
);
