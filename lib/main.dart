import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sodium/sodium_sumo.dart';

import 'app.dart';
import 'core/crypto/sodium_provider.dart';
import 'core/database/database_provider.dart';
import 'core/database/meta_database_opener.dart';
import 'core/providers/no_retry.dart';
import 'core/theme/theme_mode_controller.dart';
import 'core/widgets/boot_screen.dart';
import 'features/auth/data/drift_vault_meta_repository.dart';
import 'features/auth/presentation/controllers/auth_providers.dart';
import 'features/items/data/attachment_exporter.dart';
import 'features/settings/data/settings_repository.dart';
import 'features/settings/presentation/controllers/settings_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Paint the brand immediately while the crypto library loads and the
  // encrypted database opens (Windows/macOS have no native splash).
  runApp(const BootScreen());

  final Widget app;
  try {
    app = await _bootstrap();
  } on DatabaseKeyMissingException {
    runApp(
      const BootScreen(
        error:
            'ARKEN can’t open its data on this device because the key that '
            'protects it is missing from the system’s secure storage.\n\n'
            'If you have a .arken backup, reinstall ARKEN, create a new vault '
            'and restore the backup.',
      ),
    );
    return;
  } catch (_) {
    // No details on screen: they could include paths or system state.
    runApp(
      const BootScreen(error: 'ARKEN couldn’t start. Please restart the app.'),
    );
    return;
  }
  runApp(app);
}

Future<Widget> _bootstrap() async {
  final sodium = await SodiumSumoInit.init();
  final supportDir = await getApplicationSupportDirectory();
  final metaDb = await openMetaDatabase(sodium: sodium);
  final meta = await DriftVaultMetaRepository(metaDb).load();
  final settings = await SettingsRepository(metaDb).load();
  final prefs = await SharedPreferences.getInstance();
  // Share copies left from the last run (app killed before the sweep).
  unawaited(const PlatformAttachmentExporter().sweep());

  return ProviderScope(
    retry: noRetry,
    overrides: [
      sodiumProvider.overrideWithValue(sodium),
      appSupportDirectoryProvider.overrideWithValue(supportDir),
      metaDatabaseProvider.overrideWithValue(metaDb),
      initialVaultMetaProvider.overrideWithValue(meta),
      initialSettingsProvider.overrideWithValue(settings),
      sharedPreferencesProvider.overrideWithValue(prefs),
    ],
    child: const ArkenApp(),
  );
}
