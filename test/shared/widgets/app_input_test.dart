import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/widgets/stitch_components.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

void main() {
  testWidgets('shared input has a 48dp field and a 48dp text inset', (
    tester,
  ) async {
    await _pump(tester);
    final input = find.byType(ShadInput);
    final editable = find.byType(EditableText);
    expect(tester.getSize(input).height, greaterThanOrEqualTo(48));
    expect(tester.widget<EditableText>(editable).style.fontSize, 16);
    final label = tester.widget<Text>(find.text('Faculty email'));
    expect(label.style?.fontSize, 12);
    expect(label.style?.fontWeight, FontWeight.w600);
    expect(
      tester.getTopLeft(editable).dx - tester.getTopLeft(input).dx,
      closeTo(48, 0.1),
    );
    final decoration = tester.widget<ShadInput>(input).decoration!;
    expect(decoration.color, StitchColor.surfaceContainerLow.light);
    expect(decoration.border?.top?.width, 1);
    expect(decoration.border?.radius, StitchRadius.md);
    expect(decoration.focusedBorder?.top?.color, StitchColor.primary.light);
    expect(decoration.secondaryFocusedBorder?.top?.width, 2);

    await tester.tap(editable);
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);
  });

  testWidgets('shared input grows and remains usable at doubled text size', (
    tester,
  ) async {
    await _pump(tester);
    final normalHeight = tester.getSize(find.byType(ShadInput)).height;
    await _pump(tester, scale: 2, mode: ThemeMode.dark);
    expect(
      tester.getSize(find.byType(ShadInput)).height,
      greaterThan(normalHeight),
    );
    expect(
      tester.widget<ShadInput>(find.byType(ShadInput)).decoration?.color,
      StitchColor.surfaceContainerLow.dark,
    );
    await tester.enterText(find.byType(EditableText), 'faculty@example.org');
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pump(
  WidgetTester tester, {
  double scale = 1,
  ThemeMode mode = ThemeMode.light,
}) async {
  await tester.pumpWidget(
    ShadApp(
      theme: lightShadTheme,
      darkTheme: darkShadTheme,
      themeMode: mode,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: const Scaffold(
        body: SizedBox(
          width: 280,
          child: AppInput(label: 'Faculty email', icon: Icons.mail_outline),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
