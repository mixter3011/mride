import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mride/features/location_search/data/places_repository.dart';
import 'package:mride/features/location_search/domain/place_item.dart';
import 'package:mride/features/location_search/presentation/bloc/location_search_cubit.dart';
import 'package:mride/features/location_search/presentation/location_search_screen.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/widgets/stitch_components.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

class _FakePlacesRepository implements PlacesRepository {
  _FakePlacesRepository({
    this.saved = const [],
    this.recent = const [],
    this.campus,
    this.failAll = false,
  });

  final List<PlaceItem> saved;
  final List<PlaceItem> recent;
  final PlaceItem? campus;
  final bool failAll;

  @override
  Future<List<PlaceItem>> getSavedPlaces() async {
    if (failAll) throw Exception('socketexception: offline');
    return saved;
  }

  @override
  Future<List<PlaceItem>> getRecentPlaces({int limit = 10}) async {
    if (failAll) throw Exception('socketexception: offline');
    return recent;
  }

  @override
  Future<PlaceItem?> getCampusPlace() async {
    if (failAll) throw Exception('socketexception: offline');
    return campus;
  }
}

Widget _wrapSearch(
  LocationSearchCubit cubit, {
  ThemeMode themeMode = ThemeMode.light,
  ValueChanged<LocationSearchResult>? onCompleted,
}) {
  return ShadApp(
    theme: lightShadTheme,
    darkTheme: darkShadTheme,
    themeMode: themeMode,
    home: BlocProvider<LocationSearchCubit>.value(
      value: cubit,
      child: LocationSearchScreen(onCompleted: onCompleted),
    ),
  );
}

void main() {
  group('LocationSearchScreen (F07a)', () {
    testWidgets(
      'renders saved, single campus, recent, and Use current location rows and completes selection',
      (tester) async {
        final repo = _FakePlacesRepository(
          saved: const [
            PlaceItem(
              id: '1',
              label: 'Home',
              address: 'Sector 31, Faridabad',
              latitude: 28.45,
              longitude: 77.28,
              source: PlaceSource.saved,
            ),
          ],
          campus: const PlaceItem(
            label: 'Campus',
            address: 'MRIIRS Main Gate, Sector 43',
            latitude: 28.4505,
            longitude: 77.2830,
            source: PlaceSource.campus,
          ),
          recent: const [
            PlaceItem(
              label: 'Badkhal Mor Metro',
              address: 'Badkhal Mor Metro, Sector 19',
              latitude: 28.42,
              longitude: 77.31,
              source: PlaceSource.recent,
            ),
          ],
        );

        LocationSearchResult? completed;
        final cubit = LocationSearchCubit(
          repo,
          initialArgs: const LocationSearchArgs(
            initialField: LocationField.pickup,
          ),
          currentLocationResolver: () async => const CurrentLocationOutcome(
            status: CurrentLocationOutcomeStatus.ok,
            place: PlaceItem(
              label: 'Current location',
              address: 'Sector 31, Faridabad',
              latitude: 28.45,
              longitude: 77.28,
              source: PlaceSource.currentLocation,
            ),
          ),
        );
        addTearDown(cubit.close);

        await tester.pumpWidget(
          _wrapSearch(cubit, onCompleted: (r) => completed = r),
        );
        await tester.pumpAndSettle();

        expect(find.text('Plan your route'), findsOneWidget);
        expect(find.text('Use current location'), findsOneWidget);
        expect(find.text('Campus pickup point'), findsOneWidget);
        expect(find.text('MRIIRS Main Gate, Sector 43'), findsOneWidget);
        expect(find.text('Saved places'), findsOneWidget);
        expect(find.text('Recent'), findsOneWidget);
        expect(find.text('Badkhal Mor Metro'), findsOneWidget);
        expect(find.text('Choose on map'), findsOneWidget);

        await tester.tap(find.text('Use current location'));
        await tester.pumpAndSettle();
        expect(cubit.state.pickup?.source, PlaceSource.currentLocation);
        expect(cubit.state.activeField, LocationField.destination);
        expect(completed, isNull);

        await tester.tap(find.text('MRIIRS Main Gate, Sector 43'));
        await tester.pumpAndSettle();
        expect(completed, isNotNull);
        expect(completed!.destination.source, PlaceSource.campus);
      },
    );

    testWidgets(
      'handles missing campus (404), permission denied notice, and offline error in dark mode',
      (tester) async {
        final deniedCubit = LocationSearchCubit(
          _FakePlacesRepository(),
          currentLocationResolver: () async => const CurrentLocationOutcome(
            status: CurrentLocationOutcomeStatus.permissionDenied,
            message: 'Location permission is needed to fill your pickup.',
          ),
        );
        addTearDown(deniedCubit.close);

        await tester.pumpWidget(
          _wrapSearch(deniedCubit, themeMode: ThemeMode.dark),
        );
        await tester.pumpAndSettle();

        expect(find.text('Campus pickup point'), findsNothing);
        expect(find.byType(EmptyState), findsOneWidget);

        await tester.tap(find.text('Use current location'));
        await tester.pumpAndSettle();
        expect(
          find.text('Location permission is needed to fill your pickup.'),
          findsOneWidget,
        );

        final offlineCubit = LocationSearchCubit(
          _FakePlacesRepository(failAll: true),
        );
        addTearDown(offlineCubit.close);

        await tester.pumpWidget(
          ShadApp(
            theme: lightShadTheme,
            darkTheme: darkShadTheme,
            themeMode: ThemeMode.dark,
            home: BlocProvider<LocationSearchCubit>.value(
              value: offlineCubit,
              child: const LocationSearchScreen(key: ValueKey('offline')),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(ErrorState), findsOneWidget);
        expect(
          find.text('You are offline. Reconnect to book or message.'),
          findsOneWidget,
        );
      },
    );
  });
}
