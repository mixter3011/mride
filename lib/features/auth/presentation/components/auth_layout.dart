import 'package:flutter/material.dart';

import '../../../../shared/themes/shad_theme.dart';

class AuthLayout extends StatelessWidget {
  const AuthLayout({super.key, required this.body, this.footer});

  final Widget body;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, viewport) => SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: StitchSpace.authFormWidth,
                minHeight: viewport.maxHeight,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: StitchSpace.lg,
                  vertical: StitchSpace.xl,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    body,
                    if (footer case final footer?)
                      Padding(
                        padding: const EdgeInsets.only(top: StitchSpace.xl),
                        child: footer,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class AuthBackBar extends StatelessWidget {
  const AuthBackBar({super.key, required this.onBack, this.title = 'MRIDE'});

  final VoidCallback onBack;
  final String title;

  @override
  Widget build(BuildContext context) {
    final palette = StitchPalette.of(context);
    return Row(
      children: [
        IconButton.outlined(
          onPressed: onBack,
          tooltip: 'Go back',
          style: IconButton.styleFrom(
            minimumSize: const Size.square(StitchSpace.touchTarget),
            backgroundColor:
                palette[palette.brightness == Brightness.light
                    ? StitchColor.surfaceContainerLowest
                    : StitchColor.surfaceContainer],
            foregroundColor: palette[StitchColor.onSurface],
            side: BorderSide(color: palette[StitchColor.outlineVariant]),
          ),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        Expanded(
          child: Text(
            title,
            style: StitchText.titleMd,
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(width: StitchSpace.touchTarget),
      ],
    );
  }
}
