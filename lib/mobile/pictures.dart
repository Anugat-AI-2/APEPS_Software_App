import 'package:flutter/material.dart';

import 'jobs.dart';
import 'sample_data.dart';
import 'theme.dart';

/// Drawn stand-in for a site photo (samples use no real pictures).
class SitePhoto extends StatelessWidget {
  const SitePhoto({super.key, required this.height});
  final double height;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: CustomPaint(
          size: Size(double.infinity, height),
          painter: _SitePainter(),
        ),
      );
}

class _SitePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF9CCBF2), Color(0xFFFBE3B8)],
      ).createShader(Offset.zero & s);
    canvas.drawRect(Offset.zero & s, paint);
    Path hill(double a, double b, double c) => Path()
      ..moveTo(0, s.height * a)
      ..quadraticBezierTo(
          s.width * .35, s.height * b, s.width * .62, s.height * c)
      ..quadraticBezierTo(
          s.width * .85, s.height * (c + .12), s.width, s.height * a)
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
    canvas.drawPath(hill(.62, .3, .6), Paint()..color = const Color(0xFFD9B27A));
    canvas.drawPath(hill(.82, .66, .78), Paint()..color = const Color(0xFFB98A4E));
    // A small mixer truck.
    final u = s.height / 128, x = s.width * .42, y = s.height * .82;
    final body = Paint()..color = AppColors.amber;
    final dark = Paint()..color = AppColors.black;
    RRect box(double l, double t, double w, double h, double r) =>
        RRect.fromRectAndRadius(Rect.fromLTWH(x + l * u, y + t * u, w * u, h * u),
            Radius.circular(r * u));
    canvas.drawRRect(box(-8, -14, 92, 9, 3), dark);
    canvas.drawRRect(box(58, -42, 26, 30, 5), body);
    canvas.drawRRect(box(66, -37, 15, 12, 2), Paint()..color = const Color(0xFFDDEFFF));
    canvas.save();
    canvas.translate(x + 24 * u, y - 32 * u);
    canvas.rotate(-.22);
    canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 58 * u, height: 36 * u), body);
    canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: 7 * u, height: 35 * u), dark);
    canvas.restore();
    for (final wx in [6.0, 28.0, 70.0]) {
      canvas.drawCircle(Offset(x + wx * u, y - 3 * u), 9 * u, dark);
      canvas.drawCircle(Offset(x + wx * u, y - 3 * u), 3.5 * u,
          Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_SitePainter old) => false;
}

class PersonAvatar extends StatelessWidget {
  const PersonAvatar({super.key, this.size = 44, this.picture = 4});
  final double size;

  /// One of [count], from 0.
  final int picture;
  static const count = 20;

  /// Everybody has a picture from the start: the website picks the same one.
  static int first(String who) =>
      who.codeUnits.fold(0, (h, c) => (h * 31 + c) & 0xFFFFFFFF) % count;
  @override
  Widget build(BuildContext context) => ClipOval(
        child: Image.asset('assets/mobile/avatars/${'${picture + 1}'.padLeft(2, '0')}.webp',
            width: size, height: size, fit: BoxFit.cover,
            excludeFromSemantics: true));
}

/// The photo sent with a visit, or the drawing in the samples.
class ProofPhoto extends StatefulWidget {
  const ProofPhoto(this.proof, {super.key, required this.height});
  final VisitProof proof;
  final double height;
  @override
  State<ProofPhoto> createState() => _ProofPhotoState();
}

class _ProofPhotoState extends State<ProofPhoto> {
  Future<String?>? _link;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _link ??= SampleScope.of(context).photoOf(widget.proof);
  }

  @override
  void didUpdateWidget(ProofPhoto old) {
    super.didUpdateWidget(old);
    if (old.proof.photoKey != widget.proof.photoKey) {
      _link = SampleScope.of(context).photoOf(widget.proof);
    }
  }

  @override
  Widget build(BuildContext context) => widget.proof.photoKey == null
      ? SitePhoto(height: widget.height)
      : FutureBuilder(
          future: _link,
          builder: (context, link) => Container(
            height: widget.height,
            width: double.infinity,
            color: AppColors.wash,
            alignment: Alignment.center,
            child: link.hasData
                ? Image.network(link.data!,
                    height: widget.height,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    semanticLabel: 'Photo of the visit',
                    errorBuilder: (_, _, _) => const _NoPhoto())
                : link.hasError
                    ? const _NoPhoto()
                    : const CircularProgressIndicator()));
}

class _NoPhoto extends StatelessWidget {
  const _NoPhoto();
  @override
  Widget build(BuildContext context) =>
      const Text('The photo could not be opened', style: AppText.meta);
}

/// The photo just taken.
class TakenPhoto extends StatelessWidget {
  const TakenPhoto(this.photo, {super.key, required this.height});
  final VisitPhoto photo;
  final double height;
  @override
  Widget build(BuildContext context) => photo.bytes == null
      ? SitePhoto(height: height)
      : ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Image.memory(photo.bytes!,
              height: height,
              width: double.infinity,
              fit: BoxFit.cover,
              semanticLabel: 'Your photo'));
}
