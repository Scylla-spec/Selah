import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';

class PrivateStorage {
  PrivateStorage._();

  static final instance = PrivateStorage._();
  static const _storage = FlutterSecureStorage();

  String _scopedKey(String key) {
    final userId = SupabaseConfig.isConfigured
        ? Supabase.instance.client.auth.currentUser?.id ?? 'signed-out'
        : 'preview';
    return 'selah.$userId.$key';
  }

  Future<String?> read(String key) =>
      _storage.read(key: _scopedKey(key));

  Future<void> write(String key, String value) =>
      _storage.write(key: _scopedKey(key), value: value);

  Future<void> delete(String key) => _storage.delete(key: _scopedKey(key));
}
