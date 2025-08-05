import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mride/core/network/dio_client.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final MapController _mapController = MapController();
  LatLng? _userLocation;
  bool _isLoading = true;
  List<Marker> _markers = [];

  static const LatLng _defaultLocation = LatLng(28.4089, 77.3178);

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
  }

  Future<void> _loadUserProfile() async {
    try {
      final response = await DioClient().get('/auth/profile');
      final userData = response.data['data'];

      setState(() {
        if (userData['latitude'] != null && userData['longitude'] != null) {
          _userLocation = LatLng(
            userData['latitude'].toDouble(),
            userData['longitude'].toDouble(),
          );
        } else {
          _userLocation = _defaultLocation;
        }
        _setupUserMarker();
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Failed to load user profile: $e');
      setState(() {
        _userLocation = _defaultLocation;
        _setupUserMarker();
        _isLoading = false;
      });
    }
  }

  void _setupUserMarker() {
    if (_userLocation == null) return;

    _markers = [
      Marker(
        point: _userLocation!,
        width: 80,
        height: 80,
        child: const Icon(Icons.location_on, color: Colors.blue, size: 40),
      ),
    ];
  }

  Future<void> _logout() async {
    try {
      await DioClient().clearToken();
      await DioClient().clearRefreshToken();
      if (mounted) {
        context.go('/');
      }
    } catch (e) {
      debugPrint('Logout failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Logout failed. Please try again.')),
        );
      }
    }
  }

  void _centerOnUserLocation() {
    if (_userLocation != null) {
      _mapController.move(_userLocation!, 16.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          if (!_isLoading && _userLocation != null)
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: _userLocation!,
                initialZoom: 14.0,
                minZoom: 3.0,
                maxZoom: 18.0,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.mride',
                  maxZoom: 19,
                ),
                MarkerLayer(markers: _markers),
              ],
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
          Positioned(
            top: MediaQuery.of(context).padding.top + 16,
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
                onPressed: _logout,
                icon: const Icon(Icons.logout, color: Colors.red),
                tooltip: 'Logout',
              ),
            ),
          ),
          Positioned(
            bottom: 100,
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
                onPressed: _centerOnUserLocation,
                icon: const Icon(Icons.my_location, color: Colors.blue),
                tooltip: 'My Location',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
