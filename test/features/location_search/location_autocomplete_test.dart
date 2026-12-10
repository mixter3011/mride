import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mride/features/location_search/data/places_repository.dart';
import 'package:mride/features/location_search/domain/place_item.dart';
import 'package:mride/features/location_search/presentation/bloc/location_search_cubit.dart';
import 'package:mride/features/location_search/presentation/location_search_screen.dart';
import 'package:mride/shared/themes/shad_theme.dart';
import 'package:mride/shared/widgets/stitch_components.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

class _StubPlacesRepository implements PlacesRepository {
  _StubPlacesRepository({this.saved = const [], this.campus});

  final List<PlaceItem> saved;
  final PlaceItem? campus;

  @override
  Future<List<PlaceItem>> getSavedPlaces() async => saved;

  @override
  Future<List<PlaceItem>> getRecentPlaces({int limit = 10}) async => const [];

  @override
  Future<PlaceItem?> getCampusPlace() async => campus;
}

class _RecordedAutocompleteCall {
  _RecordedAutocompleteCall(this.query, this.sessionToken);
  final String query;
  final String sessionToken;
}

class _FakeAutocompleteClient implements PlacesAutocompleteClient {
  _FakeAutocompleteClient({this.onAutocomplete});

  final Future<List<PlaceItem>> Function(String query, String token)?
  onAutocomplete;

  final List<_RecordedAutocompleteCall> autocompleteCalls = [];
  final List<(String placeId, String token)> detailsCalls = [];
  int cancelCalls = 0;

  @override
  Future<List<PlaceItem>> autocomplete(
    String query, {
    required String sessionToken,
    LatLng? biasCenter,
  }) async {
    autocompleteCalls.add(_RecordedAutocompleteCall(query, sessionToken));
    if (onAutocomplete != null) {
      return onAutocomplete!(query, sessionToken);
    }
    return const [];
  }

  @override
  Future<PlaceItem?> fetchDetails(
    String placeId, {
    required String sessionToken,
    String? fallbackLabel,
    String? fallbackAddress,
  }) async {
    detailsCalls.add((placeId, sessionToken));
    return PlaceItem(
      placeId: placeId,
      label: fallbackLabel ?? 'Resolved',
      address: fallbackAddress ?? 'Resolved address',
      latitude: 28.45,
      longitude: 77.28,
      source: PlaceSource.autocomplete,
    );
  }

  @override
  void cancelInFlight() {
    cancelCalls++;
  }
}

void main() {
  group('LocationSearchCubit autocomplete (F07b)', () {
    test(
      'debounces rapid input and reuses one session token until selection',
      () async {
        var tokenCounter = 0;
        final client = _FakeAutocompleteClient(
          onAutocomplete: (query, _) async => [
            PlaceItem(
              placeId: 'pid-$query',
              label: '$query Plaza',
              address: '$query Plaza, Faridabad',
              source: PlaceSource.autocomplete,
            ),
          ],
        );

        final cubit = LocationSearchCubit(
          _StubPlacesRepository(),
          autocompleteClient: client,
          debounceDuration: const Duration(milliseconds: 40),
          sessionTokenGenerator: () => 'tok-${++tokenCounter}',
        );
        addTearDown(cubit.close);

        cubit.onQueryChanged(LocationField.destination, 'M');
        cubit.onQueryChanged(LocationField.destination, 'MR');
        cubit.onQueryChanged(LocationField.destination, 'MRI');

        expect(client.autocompleteCalls, isEmpty);

        await Future<void>.delayed(const Duration(milliseconds: 70));
        expect(client.autocompleteCalls.length, 1);
        expect(client.autocompleteCalls.single.query, 'MRI');
        expect(client.autocompleteCalls.single.sessionToken, 'tok-1');
        expect(client.detailsCalls, isEmpty);

        // Next typing in the same session reuses tok-1
        cubit.onQueryChanged(LocationField.destination, 'MRIIRS');
        await Future<void>.delayed(const Duration(milliseconds: 70));
        expect(client.autocompleteCalls.length, 2);
        expect(client.autocompleteCalls.last.sessionToken, 'tok-1');

        // Selecting a prediction calls details ONCE with tok-1, then rotates token
        final prediction = cubit.state.networkPredictions.single;
        await cubit.selectPlaceAsync(prediction);
        expect(client.detailsCalls, [('pid-MRIIRS', 'tok-1')]);
        expect(cubit.state.destination?.hasCoordinates, isTrue);

        // New search after selection gets a fresh session token tok-2
        cubit.onQueryChanged(LocationField.pickup, 'Sector');
        await Future<void>.delayed(const Duration(milliseconds: 70));
        expect(client.autocompleteCalls.last.sessionToken, 'tok-2');
      },
    );

    test('cancels stale requests and ignores out-of-order responses', () async {
      final slowFirst = Completer<List<PlaceItem>>();
      final fastSecond = Completer<List<PlaceItem>>();

      final client = _FakeAutocompleteClient(
        onAutocomplete: (query, _) {
          if (query == 'Sec') return slowFirst.future;
          return fastSecond.future;
        },
      );

      final cubit = LocationSearchCubit(
        _StubPlacesRepository(),
        autocompleteClient: client,
        debounceDuration: const Duration(milliseconds: 20),
      );
      addTearDown(cubit.close);

      cubit.onQueryChanged(LocationField.destination, 'Sec');
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(client.autocompleteCalls.map((c) => c.query), ['Sec']);

      final cancelsBefore = client.cancelCalls;
      cubit.onQueryChanged(LocationField.destination, 'Sector 31');
      expect(client.cancelCalls, greaterThan(cancelsBefore));
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(client.autocompleteCalls.map((c) => c.query), [
        'Sec',
        'Sector 31',
      ]);

      // Newer response finishes first
      fastSecond.complete(const [
        PlaceItem(
          placeId: 'p-new',
          label: 'Sector 31 Market',
          address: 'Sector 31 Market, Faridabad',
          source: PlaceSource.autocomplete,
        ),
      ]);
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.networkPredictions.map((p) => p.label), [
        'Sector 31 Market',
      ]);

      // Older response arrives late and MUST be ignored
      slowFirst.complete(const [
        PlaceItem(
          placeId: 'p-stale',
          label: 'Stale Sector Result',
          address: 'Stale Sector Result',
          source: PlaceSource.autocomplete,
        ),
      ]);
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.networkPredictions.map((p) => p.label), [
        'Sector 31 Market',
      ]);
    });
  });

  group('LocationSearchScreen autocomplete UI (F07b)', () {
    testWidgets(
      'shows local-first matches immediately, merges predictions with Google attribution, and handles errors',
      (tester) async {
        final networkCompleter = Completer<List<PlaceItem>>();
        final client = _FakeAutocompleteClient(
          onAutocomplete: (_, _) => networkCompleter.future,
        );
        final repo = _StubPlacesRepository(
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
        );

        final cubit = LocationSearchCubit(
          repo,
          autocompleteClient: client,
          debounceDuration: const Duration(milliseconds: 10),
        );
        addTearDown(cubit.close);

        await tester.pumpWidget(
          ShadApp(
            theme: lightShadTheme,
            darkTheme: darkShadTheme,
            themeMode: ThemeMode.light,
            home: BlocProvider<LocationSearchCubit>.value(
              value: cubit,
              child: const LocationSearchScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Attribution is hidden before predictions exist
        expect(find.text('Powered by Google'), findsNothing);

        // Type query matching local saved place; local match shows immediately
        cubit.onQueryChanged(LocationField.destination, 'Sector 31');
        await tester.pump(const Duration(milliseconds: 20));

        expect(find.text('Saved & recent matches'), findsOneWidget);
        expect(find.text('Sector 31, Faridabad'), findsOneWidget);
        expect(find.byType(SkeletonBox), findsWidgets);

        // Complete network predictions; Google attribution appears
        networkCompleter.complete(const [
          PlaceItem(
            placeId: 'p1',
            label: 'Sector 31 Community Centre',
            address: 'Sector 31 Community Centre, Faridabad',
            source: PlaceSource.autocomplete,
          ),
        ]);
        await tester.pumpAndSettle();

        expect(find.text('Sector 31 Community Centre'), findsOneWidget);
        expect(find.text('Powered by Google'), findsOneWidget);

        // Clearing field hides Google attribution
        cubit.clearField(LocationField.destination);
        await tester.pumpAndSettle();
        expect(find.text('Powered by Google'), findsNothing);
      },
    );

    testWidgets(
      'keeps local-first matches visible when network autocomplete fails in dark mode',
      (tester) async {
        final client = _FakeAutocompleteClient(
          onAutocomplete: (_, _) async =>
              throw Exception('socketexception: offline'),
        );
        final repo = _StubPlacesRepository(
          campus: const PlaceItem(
            label: 'Campus',
            address: 'MRIIRS Main Gate, Sector 43',
            latitude: 28.4505,
            longitude: 77.2830,
            source: PlaceSource.campus,
          ),
        );
        final cubit = LocationSearchCubit(
          repo,
          autocompleteClient: client,
          debounceDuration: const Duration(milliseconds: 10),
        );
        addTearDown(cubit.close);

        await tester.pumpWidget(
          ShadApp(
            theme: lightShadTheme,
            darkTheme: darkShadTheme,
            themeMode: ThemeMode.dark,
            home: BlocProvider<LocationSearchCubit>.value(
              value: cubit,
              child: const LocationSearchScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        cubit.onQueryChanged(LocationField.destination, 'MRIIRS');
        await tester.pump(const Duration(milliseconds: 30));
        await tester.pumpAndSettle();

        expect(find.text('MRIIRS Main Gate, Sector 43'), findsOneWidget);
        expect(find.byType(ErrorState), findsOneWidget);
        expect(find.text('Powered by Google'), findsNothing);
      },
    );
  });
}
