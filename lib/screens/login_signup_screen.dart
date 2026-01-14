import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'map_screen.dart';

class LoginSignupScreen extends StatefulWidget {
  @override
  State<LoginSignupScreen> createState() => _LoginSignupScreenState();
}

class _LoginSignupScreenState extends State<LoginSignupScreen> {
  bool isLogin = true;
  bool isLoading = false;

  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  GoogleMapController? _mapController;

  final LatLng _bgPosition = const LatLng(12.9716, 77.5946);

  // ================= AUTH =================

  Future<void> _authenticate() async {
    final email = emailController.text.trim();
    final password = passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      _snack("Please fill all fields");
      return;
    }

    setState(() => isLoading = true);

    try {
      if (isLogin) {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      } else {
        await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
      }

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => MapScreen()),
      );
    } on FirebaseAuthException catch (e) {
      _snack(e.message ?? "Authentication failed");
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  // ================= UI =================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // ===== MAP BACKGROUND =====
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: _bgPosition,
              zoom: 12,
            ),
            zoomControlsEnabled: false,
            myLocationButtonEnabled: false,
            onMapCreated: (c) async {
              _mapController = c;
              await c.setMapStyle(_darkMapStyle);
            },
          ),

          // ✅ GRID EFFECT
          const MapGridOverlay(),

          // ===== DARK OVERLAY =====
          Container(color: Colors.black.withOpacity(0.45)),

          // ===== GLASS CARD =====
          Center(child: _glassCard()),
        ],
      ),
    );
  }

  Widget _animatedTagline() {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      transitionBuilder: (child, animation) {
        final offsetAnimation = Tween<Offset>(
          begin: const Offset(0, 0.3),
          end: Offset.zero,
        ).animate(animation);

        return FadeTransition(
          opacity: animation,
          child: SlideTransition(position: offsetAnimation, child: child),
        );
      },
      child: Text(
        isLogin
            ? "Discover what’s happening around you."
            : "Create moments. Connect locally.",
        key: ValueKey(isLogin),
        textAlign: TextAlign.center,
        style: TextStyle(
          color: Colors.white.withOpacity(0.7),
          fontSize: 14,
          height: 1.4,
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  Widget _glassCard() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
        child: Container(
          width: 340,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.6),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white.withOpacity(0.15)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _title(),
              const SizedBox(height: 24),
              _animatedTagline(),
              _field(emailController, "Email"),
              _field(passwordController, "Password", obscure: true),
              const SizedBox(height: 20),
              isLoading ? const CircularProgressIndicator() : _authButton(),
              const SizedBox(height: 12),
              _toggleText(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _title() {
    return RichText(
      text: const TextSpan(
        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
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
    );
  }

  Widget _field(
    TextEditingController controller,
    String hint, {
    bool obscure = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: controller,
        obscureText: obscure,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: Colors.grey),
          filled: true,
          fillColor: Colors.black,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  Widget _authButton() {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.greenAccent,
          foregroundColor: Colors.black,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        onPressed: _authenticate,
        child: Text(isLogin ? "Login" : "Sign Up"),
      ),
    );
  }

  Widget _toggleText() {
    return TextButton(
      onPressed: () => setState(() => isLogin = !isLogin),
      child: Text(
        isLogin
            ? "Don't have an account? Sign up"
            : "Already have an account? Log in",
        style: const TextStyle(color: Colors.white70),
      ),
    );
  }
}

/// ================= GRID OVERLAY =================

class MapGridOverlay extends StatelessWidget {
  const MapGridOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(size: Size.infinite, painter: _GridPainter()),
    );
  }
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const double gridSize = 60;

    final paint = Paint()
      ..color = Colors.white.withOpacity(0.035)
      ..strokeWidth = 0.6;

    for (double x = 0; x <= size.width; x += gridSize) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }

    for (double y = 0; y <= size.height; y += gridSize) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}

/// ================= DARK MAP STYLE (CLEAN LABELS) =================

const String _darkMapStyle = '''
[
  {
    "elementType": "geometry",
    "stylers": [{ "color": "#1c1c1c" }]
  },
  {
    "elementType": "labels.text.fill",
    "stylers": [{ "color": "#bdbdbd" }]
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
    "stylers": [{ "color": "#2b2b2b" }]
  },
  {
    "featureType": "poi",
    "elementType": "labels.text.fill",
    "stylers": [{ "color": "#8f8f8f" }]
  },
  {
    "featureType": "water",
    "elementType": "geometry",
    "stylers": [{ "color": "#000000" }]
  }
]
''';
