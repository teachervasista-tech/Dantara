import 'package:supabase_flutter/supabase_flutter.dart' show LocalStorage;

import 'encrypted_store.dart';
import 'offline_store.dart';
import 'secure_session.dart';

/// Where patient data is kept for working offline: encrypted on this device.
OfflineStore openDeviceStore() => EncryptedOfflineStore(PrefsOfflineStore(), const SystemSecretStore());

/// Where the sign-in is kept; null for Supabase's own storage.
LocalStorage? openSessionStorage(String supabaseUrl) => SecureSessionStorage(supabaseUrl: supabaseUrl);
