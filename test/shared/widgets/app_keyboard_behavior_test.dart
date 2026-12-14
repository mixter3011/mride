import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/widgets/app_keyboard_behavior.dart';
import 'package:mride/shared/widgets/stitch_components.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

void main() {
  testWidgets(
    'outside taps dismiss the keyboard and still activate buttons',
    (tester) async {
      var pressed = false;
      await tester.pumpWidget(
        ShadApp(
          theme: lightShadTheme,
          builder: (_, child) => AppKeyboardBehavior(child: child!),
          home: Scaffold(
            body: ListView(
              children: [
                const AppInput(label: 'Test input'),
                const SizedBox(height: 60, child: Text('Outside')),
                AppButton(label: 'Action', onPressed: () => pressed = true),
                const TextField(),
                const TextFieldTapRegion(child: SizedBox(height: 800)),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final input = find.byType(EditableText).first;
      final focus = tester.widget<EditableText>(input).focusNode;

      await tester.tap(input);
      await tester.pump();
      expect(focus.hasFocus, isTrue);
      await tester.tap(find.text('Outside'));
      await tester.pump();
      expect(focus.hasFocus, isFalse);

      await tester.tap(input);
      await tester.pump();
      expect(focus.hasFocus, isTrue);
      await tester.tap(find.text('Action'));
      await tester.pump();
      expect(pressed, isTrue);
      expect(focus.hasFocus, isFalse);

      final nativeField = find.byType(TextField);
      await tester.tap(nativeField);
      await tester.pump();
      final nativeFocus = tester
          .widget<EditableText>(find.byType(EditableText).last)
          .focusNode;
      expect(nativeFocus.hasFocus, isTrue);
      // Start in the field's tap group so only the scroll drag dismisses it.
      await tester.dragFrom(const Offset(100, 400), const Offset(0, -150));
      await tester.pumpAndSettle();
      expect(nativeFocus.hasFocus, isFalse);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.iOS,
      TargetPlatform.android,
    }),
  );
}
