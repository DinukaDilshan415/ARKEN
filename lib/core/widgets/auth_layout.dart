import 'package:material_ui/material_ui.dart';

/// Page frame for pre-unlock screens: safe area, padding, a centered column
/// capped at [maxWidth] on desktop, and a [footer] pinned to the bottom when
/// there is room (scrolls with the content otherwise).
///
/// No `IntrinsicHeight`: intrinsic sizes are estimates that can disagree
/// with the real layout by a few pixels (fonts, text scaling), which showed
/// up as "bottom overflowed" on phones. Instead the column is at least as
/// tall as the viewport and `spaceBetween` pushes the footer down.
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.child,
    this.footer,
    this.maxWidth = 460,
  });

  final Widget child;
  final Widget? footer;
  final double maxWidth;

  static const _padding = 24.0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.all(_padding),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: maxWidth,
                  minHeight: (constraints.maxHeight - _padding * 2).clamp(
                    0,
                    double.infinity,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    child,
                    if (footer != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 24),
                        child: footer,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
