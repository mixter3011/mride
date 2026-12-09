import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mride/features/home/presentation/bloc/home_cubit.dart';
import 'package:mride/features/home/presentation/bloc/home_state.dart';
import 'package:mride/features/home/presentation/bloc/toggle_cubit.dart';
import 'package:mride/features/home/presentation/components/greeting.dart';
import 'package:mride/features/home/presentation/components/header.dart';
import 'package:mride/features/home/presentation/components/sidebar.dart';
import 'package:mride/features/home/presentation/components/toggle.dart';
import 'package:mride/features/rides/presentation/components/ride_offer_form.dart';
import 'package:mride/features/home/presentation/components/ride_search_bar.dart';
import 'package:mride/core/services/location.dart';

import '../../../core/services/location_cache.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final GlobalKey<RideSearchBarState> _searchBarKey =
      GlobalKey<RideSearchBarState>();

  @override
  void initState() {
    super.initState();
    final homeCubit = BlocProvider.of<HomeCubit>(context);
    if (homeCubit.state is! HomeLoaded) {
      homeCubit.loadUserProfile();
    }
    BlocProvider.of<ToggleCubit>(context).switchToRequest();
  }

  void _openDrawer() {
    _scaffoldKey.currentState?.openDrawer();
  }

  void _handleMenuItemTap(String menuItem) {
    switch (menuItem) {
      case 'Home':
        break;
      case 'History':
        Navigator.pop(context);
        context.go('/history');
        break;
      case 'Inbox':
        Navigator.pop(context);
        context.go('/notifications');
        break;
      case 'Settings':
        Navigator.pop(context);
        context.go('/settings');
        break;
      case 'Subscriptions':
        Navigator.pop(context);
        context.go('/subscriptions');
        break;
      case 'Chat':
        Navigator.pop(context);
        context.go('/chat');
        break;
    }
    Navigator.pop(context);
  }

  void _handleTextSearch(String from, String to) {
    final homeCubit = BlocProvider.of<HomeCubit>(context);
    homeCubit.searchRidesByText(from, to);
  }

  void _handleSearchButtonPress() {
    final searchBarState = _searchBarKey.currentState;
    if (searchBarState != null && searchBarState.hasValidLocations) {
      searchBarState.performSearch();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter both pickup and destination'),
          backgroundColor: Colors.orange,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  void _handleSearch(
    LocationSuggestion pickup,
    LocationSuggestion destination,
  ) {
    final homeCubit = BlocProvider.of<HomeCubit>(context);

    homeCubit.clearRouteMarkers();
    homeCubit.clearPolylines();

    if (pickup.latitude != null && pickup.longitude != null) {
      final pickupMarker = Marker(
        markerId: const MarkerId('search_pickup'),
        position: LatLng(pickup.latitude!, pickup.longitude!),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
        infoWindow: InfoWindow(title: 'Pickup', snippet: pickup.mainText),
      );
      homeCubit.addMarker(pickupMarker);
    }

    if (destination.latitude != null && destination.longitude != null) {
      final destMarker = Marker(
        markerId: const MarkerId('search_destination'),
        position: LatLng(destination.latitude!, destination.longitude!),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
        infoWindow: InfoWindow(
          title: 'Destination',
          snippet: destination.mainText,
        ),
      );
      homeCubit.addMarker(destMarker);
    }

    if (pickup.latitude != null && destination.latitude != null) {
      _drawSearchRoute(pickup, destination, homeCubit);
    }

    homeCubit.fitMarkersInView({'search_pickup', 'search_destination'});
  }

  Future<void> _drawSearchRoute(
    LocationSuggestion pickup,
    LocationSuggestion destination,
    HomeCubit homeCubit,
  ) async {
    final locationService = GoogleMapsLocationService();
    try {
      final route = await locationService.getDirectionsRoute(
        pickup,
        destination,
      );
      if (route != null) {
        await homeCubit.addPolyline(route);
      }
    } catch (e) {
      debugPrint('Route drawing error: $e');
    } finally {
      locationService.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      resizeToAvoidBottomInset: false,
      drawer: BlocBuilder<HomeCubit, HomeState>(
        builder: (context, state) {
          if (state is HomeLoaded) {
            return CustomSidebar(
              userName: state.user.name,
              userEmail: state.user.email,
              onLogout: () {
                Navigator.pop(context);
                BlocProvider.of<HomeCubit>(context).logout();
              },
              onMenuItemTap: _handleMenuItemTap,
            );
          }
          return CustomSidebar(
            userName: 'Loading...',
            userEmail: 'loading@example.com',
            onLogout: () {
              Navigator.pop(context);
              BlocProvider.of<HomeCubit>(context).logout();
            },
            onMenuItemTap: _handleMenuItemTap,
          );
        },
      ),
      body: MultiBlocListener(
        listeners: [
          BlocListener<HomeCubit, HomeState>(
            listener: (context, state) {
              if (state is HomeError) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(state.message),
                    backgroundColor: Colors.red,
                  ),
                );
              } else if (state is HomeLoggedOut) {
                context.go('/');
              }
            },
          ),
          BlocListener<ToggleCubit, ToggleState>(
            listener: (context, toggleState) {
              final homeCubit = BlocProvider.of<HomeCubit>(context);

              if (toggleState is ToggleRequest) {
                homeCubit.toggleUserMarker(true);
                homeCubit.clearSearch();
              } else if (toggleState is ToggleOffer) {
                homeCubit.toggleUserMarker(false);
                homeCubit.clearSearch();
              }
            },
          ),
        ],
        child: BlocBuilder<HomeCubit, HomeState>(
          builder: (context, state) {
            return Stack(
              children: [
                if (state is HomeLoaded)
                  GoogleMap(
                    initialCameraPosition: CameraPosition(
                      target: state.userLocation,
                      zoom: 14.0,
                    ),
                    markers: state.markers,
                    polylines: state.polylines,
                    onMapCreated: (GoogleMapController controller) {
                      BlocProvider.of<HomeCubit>(
                        context,
                      ).setMapController(controller);
                    },
                    onCameraMove: (CameraPosition position) {
                      BlocProvider.of<HomeCubit>(
                        context,
                      ).onCameraMove(position);
                    },
                    myLocationEnabled: true,
                    myLocationButtonEnabled: false,
                    zoomControlsEnabled: false,
                    mapToolbarEnabled: false,
                    liteModeEnabled: false,
                    trafficEnabled: false,
                    buildingsEnabled: true,
                    compassEnabled: false,
                    rotateGesturesEnabled: true,
                    scrollGesturesEnabled: true,
                    tiltGesturesEnabled: true,
                    zoomGesturesEnabled: true,
                  )
                else
                  Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFF2A2A4E), Color(0xFF1A1A2E)],
                      ),
                    ),
                    child: const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    ),
                  ),

                HeaderComponent(
                  onMenuPressed: _openDrawer,
                  onNotifPressed: () => context.go('/notifications'),
                ),

                const ToggleComponent(),

                Positioned(
                  top: 140,
                  left: 0,
                  right: 0,
                  child: RideSearchBar(
                    key: _searchBarKey,
                    onSearch: _handleSearch,
                    onTextSearch: _handleTextSearch,
                  ),
                ),

                Positioned(
                  bottom: 540,
                  right: 16,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: IconButton(
                      onPressed: _handleSearchButtonPress,
                      icon: const Icon(
                        Icons.search,
                        color: Colors.blue,
                        size: 20,
                      ),
                      tooltip: 'Search Rides',
                    ),
                  ),
                ),

                Positioned(
                  bottom: 480,
                  right: 16,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: IconButton(
                      onPressed: () => BlocProvider.of<HomeCubit>(
                        context,
                      ).centerOnUserLocation(),
                      icon: const Icon(
                        Icons.my_location,
                        color: Colors.blue,
                        size: 20,
                      ),
                      tooltip: 'My Location',
                    ),
                  ),
                ),

                if (state is HomeLoaded)
                  BlocBuilder<ToggleCubit, ToggleState>(
                    builder: (context, toggleState) {
                      if (toggleState is ToggleRequest) {
                        return GreetingComponent(
                          userName: state.user.name,
                          nearbyRides: state.nearbyRides,
                          joinedRides: state.joinedRides,
                          currentUserId: state.currentUserId,
                          searchResults: state.searchResults,
                          isSearchMode: state.isSearchMode,
                        );
                      } else if (toggleState is ToggleOffer) {
                        return RideOfferForm(shouldClose: false);
                      } else if (toggleState is ToggleOfferClosing) {
                        return RideOfferForm(shouldClose: true);
                      }
                      return const SizedBox.shrink();
                    },
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
