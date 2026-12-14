import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/widgets/stitch_components.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

void main() {
  testWidgets('floating navigation fits a narrow device and its safe area', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ShadApp(
        theme: lightShadTheme,
        darkTheme: darkShadTheme,
        themeMode: ThemeMode.dark,
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              padding: const EdgeInsets.only(bottom: 24),
              textScaler: TextScaler.linear(2),
            ),
            child: Scaffold(
              bottomNavigationBar: AppBottomNav(
                selected: AppTab.rides,
                unreadChats: 120,
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final pill = find
        .descendant(
          of: find.byType(AppBottomNav),
          matching: find.byType(Material),
        )
        .first;
    expect(tester.getBottomLeft(pill).dy, lessThanOrEqualTo(616));
    for (final tab in AppTab.values) {
      final area = tester.getSize(find.byKey(ValueKey('nav_${tab.name}')));
      expect(area.width, greaterThanOrEqualTo(StitchSpace.touchTarget));
      expect(area.height, greaterThanOrEqualTo(StitchSpace.touchTarget));
    }
    expect(find.text('99+'), findsOneWidget);
    expect(find.bySemanticsLabel('Chats, 120 unread messages'), findsOneWidget);
    expect(find.text('My Rides'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('Stitch components render and act in ${mode.name}', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final semantics = tester.ensureSemantics();
      var actionCount = 0;
      var input = '';
      var selected = AppTab.home;
      var filter = 'Created';

      await tester.pumpWidget(
        ShadApp(
          theme: lightShadTheme,
          darkTheme: darkShadTheme,
          themeMode: mode,
          home: Scaffold(
            bottomNavigationBar: AppBottomNav(
              selected: selected,
              onSelected: (tab) => selected = tab,
            ),
            body: SingleChildScrollView(
              child: Column(
                children: [
                  const AppAvatar(name: 'Ananya Sharma'),
                  AppInput(
                    label: 'Faculty email',
                    icon: Icons.email_rounded,
                    onChanged: (value) => input = value,
                  ),
                  AppSegmentedControl(
                    options: const {'Created': 'Created', 'Joined': 'Joined'},
                    selected: filter,
                    onSelected: (value) => filter = value,
                  ),
                  const SkeletonBox(
                    height: StitchSpace.lg,
                    semanticLabel: 'Loading rides',
                  ),
                  EmptyState(
                    title: 'No rides nearby',
                    message: 'Try another pickup.',
                    actionLabel: 'Offer a ride',
                    onAction: () => actionCount++,
                  ),
                  ErrorState(
                    title: 'Could not load rides',
                    message: 'Check your connection.',
                    actionLabel: 'Try again',
                    onRetry: () => actionCount++,
                  ),
                  const AppRideCard(
                    route: 'Sector 31 → Campus',
                    departure: 'Today, 08:20',
                    status: StatusChip(
                      label: 'Scheduled',
                      tone: StatusTone.success,
                    ),
                  ),
                  const AppNotificationTile(
                    title: 'Passenger joined',
                    message: 'A seat was reserved.',
                    icon: Icons.person_add_rounded,
                    unread: true,
                    timestamp: '12m',
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      final context = tester.element(find.byType(AppBottomNav));
      expect(
        StitchPalette.of(context)[StitchColor.primary],
        mode == ThemeMode.light
            ? const Color(0xFF004AC6)
            : const Color(0xFFB4C5FF),
      );
      expect(find.text('AS'), findsOneWidget);
      expect(find.bySemanticsLabel('Loading rides'), findsOneWidget);
      expect(find.bySemanticsLabel('Scheduled'), findsOneWidget);
      semantics.dispose();
      expect(find.text('Passenger joined'), findsOneWidget);

      await tester.enterText(find.byType(EditableText), 'faculty@mriu.edu.in');
      expect(input, 'faculty@mriu.edu.in');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Joined'));
      await tester.tap(find.text('Offer a ride'));
      await tester.tap(find.text('Try again'));
      await tester.tap(find.byKey(const ValueKey('nav_rides')));
      expect(filter, 'Joined');
      expect(actionCount, 2);
      expect(selected, AppTab.rides);
      expect(tester.takeException(), isNull);
    });
  }
}
