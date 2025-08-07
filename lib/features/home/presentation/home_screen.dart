import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mride/features/home/presentation/bloc/home_cubit.dart';
import 'package:mride/features/home/presentation/components/greeting.dart';
import 'package:mride/features/home/presentation/components/header.dart';
import 'package:mride/features/home/presentation/components/toggle.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String selectedToggle = 'Request';

  @override
  void initState() {
    super.initState();
    BlocProvider.of<HomeCubit>(context).loadUserProfile();
  }

  void _openDrawer() {
    Scaffold.of(context).openDrawer();
  }

  void _handleToggle(String option) {
    setState(() {
      selectedToggle = option;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            const DrawerHeader(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF2A2A4E), Color(0xFF1A1A2E)],
                ),
              ),
              child: Text(
                'Menu',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.home),
              title: const Text('Home'),
              onTap: () {
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.person),
              title: const Text('Profile'),
              onTap: () {
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.history),
              title: const Text('Ride History'),
              onTap: () {
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.settings),
              title: const Text('Settings'),
              onTap: () {
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
      body: BlocConsumer<HomeCubit, HomeState>(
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
                  onMapCreated: (GoogleMapController controller) {
                    BlocProvider.of<HomeCubit>(
                      context,
                    ).setMapController(controller);
                  },
                  onCameraMove: (CameraPosition position) {
                    BlocProvider.of<HomeCubit>(context).onCameraMove(position);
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
                onLogoutPressed: () =>
                    BlocProvider.of<HomeCubit>(context).logout(),
              ),

              const SizedBox(width: 20),

              ToggleComponent(
                selectedOption: selectedToggle,
                onToggle: _handleToggle,
              ),

              Positioned(
                bottom: 200,
                right: 16,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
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
                    icon: const Icon(Icons.my_location, color: Colors.blue),
                    tooltip: 'My Location',
                  ),
                ),
              ),

              if (state is HomeLoaded)
                GreetingComponent(userName: state.user.name),
            ],
          );
        },
      ),
    );
  }
}
