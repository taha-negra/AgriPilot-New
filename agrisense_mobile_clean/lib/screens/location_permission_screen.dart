import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/location_choice.dart';
import '../services/location_service.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/app_top_bar.dart';
import '../widgets/profile_icon_button.dart';
import 'exploitation_form_screen.dart';
import 'onboarding_step_screen.dart';

class LocationPermissionScreen extends StatefulWidget {
  const LocationPermissionScreen({super.key, required this.user});

  final AppUser user;

  @override
  State<LocationPermissionScreen> createState() =>
      _LocationPermissionScreenState();
}

class _LocationPermissionScreenState extends State<LocationPermissionScreen> {
  final _locationService = AppLocationService();

  bool _isLoading = false;
  late AppUser _currentUser;

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
  }

  Future<void> _allowLocation() async {
    setState(() => _isLoading = true);
    try {
      final location = await _locationService.determineCurrentLocation();
      _openForm(location);
    } on AppLocationException catch (error) {
      _showMessage(error.message);
      _openForm(const LocationChoice(allowed: false));
    } catch (_) {
      _showMessage('Position non détectée. Saisissez les coordonnées');
      _openForm(const LocationChoice(allowed: false));
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showMessage(String message, {AgriSnackType type = AgriSnackType.info}) {
    AgriSnackBar.show(context, message, type: type);
  }

  void _denyLocation() {
    _openForm(const LocationChoice(allowed: false));
  }

  void _openForm(LocationChoice location) {
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => OnboardingStepIntroScreen(
          stepLabel: 'Etape 2 sur 5',
          title: 'Creer la fiche exploitation',
          message:
              'Vous allez renseigner les informations de base de la ferme avant de passer aux parcelles.',
          icon: Icons.agriculture_outlined,
          items: const [
            'Indiquez le nom de l exploitation et sa superficie si elle est connue.',
            'Verifiez le point GPS de la ferme sur la carte.',
            'Choisissez le nombre de parcelles a enregistrer.',
          ],
          buttonLabel: 'Renseigner l exploitation',
          destinationBuilder: (_) =>
              ExploitationFormScreen(user: _currentUser, location: location),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7FCFA),
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: 'AgriPilot',
              actions: [
                ProfileIconButton(
                  user: _currentUser,
                  onUserChanged: (user) => setState(() => _currentUser = user),
                ),
              ],
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 36),
                  child: _PermissionCard(
                    isLoading: _isLoading,
                    onAllow: _allowLocation,
                    onDeny: _denyLocation,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.isLoading,
    required this.onAllow,
    required this.onDeny,
  });

  final bool isLoading;
  final VoidCallback onAllow;
  final VoidCallback onDeny;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
            child: Column(
              children: [
                const Text(
                  'Détecter votre position ?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.black,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  "Elle sert seulement à centrer la carte si vous êtes près de l’exploitation. Vous choisirez ensuite l’emplacement à enregistrer.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.black.withValues(alpha: 0.78),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    height: 1.15,
                  ),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(left: 10, bottom: 5),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.navigation, color: Color(0xFF1D7FF2), size: 12),
                  SizedBox(width: 3),
                  Text(
                    'Precise: On',
                    style: TextStyle(
                      color: Color(0xFF1D7FF2),
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(
            height: 150,
            width: double.infinity,
            child: _MapPreview(),
          ),
          _ActionRow(
            label: isLoading ? 'Localisation...' : 'Détecter ma position',
            onTap: isLoading ? null : onAllow,
          ),
          _ActionRow(
            label: "Choisir l’emplacement manuellement",
            onTap: isLoading ? null : onDeny,
            isLast: true,
          ),
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.label,
    required this.onTap,
    this.isLast = false,
  });

  final String label;
  final VoidCallback? onTap;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: isLast
              ? null
              : Border(
                  bottom: BorderSide(
                    color: Colors.black.withValues(alpha: 0.08),
                  ),
                ),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Color(0xFF1477D4),
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _MapPreview extends StatelessWidget {
  const _MapPreview();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _MapPreviewPainter());
  }
}

class _MapPreviewPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Ciel dégradé
    final skyGradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        const Color(0xFFE8F4FD),
        const Color(0xFFD6EBF8),
        const Color(0xFFC5E0D8),
      ],
    );
    canvas.drawRect(
      Offset.zero & size,
      Paint()..shader = skyGradient.createShader(Offset.zero & size),
    );

    void polygon(Color color, List<Offset> points) {
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final point in points.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }
      path.close();
      canvas.drawPath(path, Paint()..color = color);
    }

    // Champs modernes — couleurs douces
    polygon(const Color(0xFF7CB87A), [
      Offset(size.width * 0.05, size.height * 0.35),
      Offset(size.width * 0.55, size.height * 0.28),
      Offset(size.width * 0.50, size.height * 0.95),
      Offset(size.width * 0.02, size.height * 0.90),
    ]);
    polygon(const Color(0xFF9BC677), [
      Offset(size.width * 0.58, size.height * 0.25),
      Offset(size.width * 0.98, size.height * 0.30),
      Offset(size.width * 0.95, size.height * 0.92),
      Offset(size.width * 0.52, size.height * 0.98),
    ]);
    polygon(const Color(0xFFB8D66E), [
      Offset(size.width * 0.68, size.height * 0.42),
      Offset(size.width * 0.92, size.height * 0.38),
      Offset(size.width * 0.88, size.height * 0.78),
      Offset(size.width * 0.65, size.height * 0.75),
    ]);
    polygon(const Color(0xFFD4C49A), [
      Offset(size.width * 0.12, size.height * 0.55),
      Offset(size.width * 0.45, size.height * 0.50),
      Offset(size.width * 0.42, size.height * 0.85),
      Offset(size.width * 0.08, size.height * 0.82),
    ]);

    // Routes fines
    final road = Paint()
      ..color = const Color(0xFFF5F0E6)
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(size.width * 0.08, size.height * 0.95),
      Offset(size.width * 0.48, size.height * 0.32),
      road,
    );
    final thinRoad = Paint()
      ..color = const Color(0xFFEDE8DC)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(size.width * 0.55, size.height * 0.98),
      Offset(size.width * 0.85, size.height * 0.35),
      thinRoad,
    );

    // Marker
    final pinCenter = Offset(size.width * 0.70, size.height * 0.58);

    // Cercle de précision
    canvas.drawCircle(
      pinCenter,
      28,
      Paint()
        ..color = const Color(0xFF12A36F).withValues(alpha: 0.12)
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      pinCenter,
      28,
      Paint()
        ..color = const Color(0xFF12A36F).withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // Ombre
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(pinCenter.dx, pinCenter.dy + 18),
        width: 18,
        height: 8,
      ),
      Paint()
        ..color = const Color(0xFF000000).withValues(alpha: 0.15)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );

    // Pin
    final pinPath = Path()
      ..moveTo(pinCenter.dx, pinCenter.dy - 18)
      ..quadraticBezierTo(
        pinCenter.dx + 14,
        pinCenter.dy - 6,
        pinCenter.dx + 14,
        pinCenter.dy + 4,
      )
      ..quadraticBezierTo(
        pinCenter.dx + 14,
        pinCenter.dy + 14,
        pinCenter.dx,
        pinCenter.dy + 24,
      )
      ..quadraticBezierTo(
        pinCenter.dx - 14,
        pinCenter.dy + 14,
        pinCenter.dx - 14,
        pinCenter.dy + 4,
      )
      ..quadraticBezierTo(
        pinCenter.dx - 14,
        pinCenter.dy - 6,
        pinCenter.dx,
        pinCenter.dy - 18,
      )
      ..close();
    canvas.drawPath(pinPath, Paint()..color = const Color(0xFF12A36F));
    canvas.drawCircle(
      pinCenter.translate(0, -2),
      7,
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(
      pinCenter.translate(0, -2),
      3.5,
      Paint()..color = const Color(0xFF06472F),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
