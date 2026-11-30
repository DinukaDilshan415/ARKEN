import 'package:material_ui/material_ui.dart';

import 'package:arken/core/theme/arken_palettes.dart';
import 'package:arken/core/theme/arken_theme.dart';

import 'arken_logo.dart';

import 'package:arken/core/theme/arken_status_colors.dart';

/// First frame of the app: the logo on the brand background while libsodium
/// loads and the encrypted database opens. On Android/iOS it continues the
/// native splash seamlessly; on Windows/macOS (no native splash) it replaces
/// a blank window. With [error], explains why the app can't start.
class BootScreen extends StatelessWidget {
  const BootScreen({super.key, this.error});

  final String? error;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ARKEN',
      debugShowCheckedModeBanner: false,
      // Matches the native splash (Midnight dark), which is drawn before
      // the saved palette is known. No Google Fonts: nothing may be fetched
      // before the app is up.
      theme: ArkenTheme.build(
        ArkenPalette.midnightBlue,
        Brightness.dark,
        useGoogleFonts: false,
      ),
      // Builder: colours must come from the theme above, not this context.
      home: Builder(
        builder: (context) => Scaffold(
          backgroundColor: context.colors.surface,
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const ArkenLogo(size: 72),
                  if (error != null) ...[
                    const SizedBox(height: 28),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Text(
                        error!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: context.colors.onSurface,
                          fontSize: 16,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
