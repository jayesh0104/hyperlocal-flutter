import 'dart:convert';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';

import 'login_signup_screen.dart';

class MapScreen extends StatefulWidget {
  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  GoogleMapController? _mapController;

  LatLng _initialPosition = const LatLng(12.9716, 77.5946);
  LatLng? _selectedLocation;

  bool _isSelectingLocation = false;
  bool isLoading = false;

  Set<Marker> _markers = {};

  @override
  void initState() {
    super.initState();
    _getUserLocation();
    _fetchEvents();
  }

  // ================= LOCATION =================

  Future<void> _getUserLocation() async {
    final permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever)
      return;

    final pos = await Geolocator.getCurrentPosition();
    if (!mounted) return;

    setState(() {
      _initialPosition = LatLng(pos.latitude, pos.longitude);
    });
  }

  // ================= EVENTS =================

  Future<void> _fetchEvents() async {
    setState(() => isLoading = true);

    try {
      final res = await http.get(Uri.parse('http://localhost:3000/events'));
      if (res.statusCode == 200) {
        final List data = json.decode(res.body);

        _markers = data.map<Marker>((event) {
          final loc = event['location'];
          return Marker(
            markerId: MarkerId(event['id'].toString()),
            position: LatLng(loc['lat'], loc['lng']),
            infoWindow: InfoWindow(
              title: event['name'],
              snippet: "Tap to RSVP",
              onTap: () => _rsvpToEvent(event['id']),
            ),
          );
        }).toSet();
      }
    } catch (_) {}

    if (mounted) setState(() => isLoading = false);
  }

  // ================= ADD EVENT =================

  Future<void> _addEvent(String name, String type, LatLng location) async {
    await http.post(
      Uri.parse('http://localhost:3000/events'),
      headers: {"Content-Type": "application/json"},
      body: json.encode({
        "name": name,
        "type": type,
        "location": {"lat": location.latitude, "lng": location.longitude},
      }),
    );

    _fetchEvents();
  }

  // ================= RSVP =================

  Future<void> _rsvpToEvent(int id) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    await http.post(
      Uri.parse('http://localhost:3000/events/$id/rsvp'),
      headers: {"Content-Type": "application/json"},
      body: json.encode({"userId": user.uid}),
    );

    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text("RSVP successful 🎉")));
  }

  // ================= LOCATION FLOW =================

  Future<void> _startLocationSelection() async {
    await Future.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;

    setState(() {
      _isSelectingLocation = true;
      _selectedLocation = null;
    });
  }

  void _openAddEventSheet(LatLng location) {
    final nameCtrl = TextEditingController();
    final typeCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.grey[900],
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _sheetHandle(),
            _darkField(nameCtrl, "Event Name"),
            _darkField(typeCtrl, "Event Type"),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: () {
                  _addEvent(nameCtrl.text, typeCtrl.text, location);
                  Navigator.pop(context);
                },
                child: const Text("Create Event"),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ================= UI =================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: _initialPosition,
              zoom: 13,
            ),
            markers: {
              ..._markers,
              if (_selectedLocation != null)
                Marker(
                  markerId: const MarkerId("selected"),
                  position: _selectedLocation!,
                  icon: BitmapDescriptor.defaultMarkerWithHue(
                    BitmapDescriptor.hueAzure,
                  ),
                ),
            },
            onTap: (latLng) {
              if (!_isSelectingLocation) return;
              setState(() {
                _selectedLocation = latLng;
                _isSelectingLocation = false;
              });
              _openAddEventSheet(latLng);
            },
            onMapCreated: (c) async {
              _mapController = c;
              await c.setMapStyle(_darkMapStyle);
            },
          ),

          // ===== TOP BAR =====
          Positioned(top: 40, left: 0, right: 0, child: _topNavBar()),

          // ===== ADD EVENT BUTTON (CENTER) =====
          Positioned(bottom: 30, left: 0, right: 0, child: _addEventButton()),

          if (_isSelectingLocation)
            const Center(
              child: Icon(Icons.add_location_alt, size: 42, color: Colors.red),
            ),

          if (isLoading) const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }

  // ================= WIDGETS =================

  Widget _addEventButton() {
    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 500),
      tween: Tween(begin: 0.9, end: 1.0),
      curve: Curves.easeOutBack,
      builder: (context, value, _) {
        return Transform.scale(
          scale: value,
          child: Center(
            child: GestureDetector(
              onTap: _startLocationSelection,
              child: Container(
                height: 56,
                padding: const EdgeInsets.symmetric(horizontal: 28),
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(
                    color: Colors.greenAccent.withOpacity(0.6),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.greenAccent.withOpacity(0.35),
                      blurRadius: 20,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(Icons.add_location_alt, color: Colors.greenAccent),
                    SizedBox(width: 10),
                    Text(
                      "Add Event",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _topNavBar() {
    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 600),
      tween: Tween(begin: 0.0, end: 1.0),
      builder: (context, value, _) {
        return Transform.translate(
          offset: Offset(0, -20 * (1 - value)),
          child: Opacity(
            opacity: value,
            child: Container(
              height: 56,
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.75),
                borderRadius: BorderRadius.circular(30),
                boxShadow: [
                  BoxShadow(
                    color: Colors.greenAccent.withOpacity(0.25),
                    blurRadius: 20,
                  ),
                ],
              ),
              child: Row(
                children: [
                  RichText(
                    text: const TextSpan(
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                      children: [
                        TextSpan(
                          text: "Hyper",
                          style: TextStyle(color: Colors.greenAccent),
                        ),
                        TextSpan(
                          text: "Local",
                          style: TextStyle(color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.logout, color: Colors.white),
                    onPressed: () async {
                      await FirebaseAuth.instance.signOut();
                      if (!mounted) return;
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(builder: (_) => LoginSignupScreen()),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _darkField(TextEditingController c, String hint) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: Colors.grey),
          filled: true,
          fillColor: Colors.black,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  Widget _sheetHandle() {
    return Container(
      width: 48,
      height: 5,
      margin: const EdgeInsets.only(bottom: 18),
      decoration: BoxDecoration(
        color: Colors.grey,
        borderRadius: BorderRadius.circular(10),
      ),
    );
  }
}

// ================= DARK MAP STYLE =================

const String _darkMapStyle = '''
[
  {
    "elementType": "geometry",
    "stylers": [
      { "color": "#1c1c1c" }
    ]
  },
  {
    "elementType": "labels.text.fill",
    "stylers": [
      { "color": "#bdbdbd" }
    ]
  },
  {
    "elementType": "labels.text.stroke",
    "stylers": [
      { "color": "#00000000" },
      { "weight": 0 }
    ]
  },
  {
    "featureType": "road",
    "elementType": "geometry",
    "stylers": [
      { "color": "#2b2b2b" }
    ]
  },
  {
    "featureType": "road",
    "elementType": "labels.text.fill",
    "stylers": [
      { "color": "#9e9e9e" }
    ]
  },
  {
    "featureType": "poi",
    "elementType": "labels.text.fill",
    "stylers": [
      { "color": "#8f8f8f" }
    ]
  },
  {
    "featureType": "water",
    "elementType": "geometry",
    "stylers": [
      { "color": "#000000" }
    ]
  },
  {
    "featureType": "water",
    "elementType": "labels.text.fill",
    "stylers": [
      { "color": "#6e6e6e" }
    ]
  }
]
''';
