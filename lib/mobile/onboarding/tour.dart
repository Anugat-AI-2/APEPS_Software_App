import 'package:flutter/material.dart';

import '../theme.dart';

class TourStop {
  const TourStop(this.target, this.title, this.text);
  final GlobalKey target;
  final String title, text;
}

/// Coach marks over the real screen: everything dims except the thing being
/// explained. It can be skipped at any time and replayed from Help.
class TourOverlay extends StatefulWidget {
  const TourOverlay({super.key, required this.stops, required this.onDone});
  final List<TourStop> stops;
  final VoidCallback onDone;
  @override
  State<TourOverlay> createState() => _TourOverlayState();
}

class _TourOverlayState extends State<TourOverlay> {
  int _index = 0;
  Rect? _hole;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _show(0));
  }

  Future<void> _show(int index) async {
    final target = widget.stops[index].target.currentContext;
    if (target == null) return widget.onDone();
    if (Scrollable.maybeOf(target) != null) {
      await Scrollable.ensureVisible(target,
          alignment: .25, duration: const Duration(milliseconds: 250));
    }
    if (!mounted || !target.mounted) return;
    final box = target.findRenderObject()! as RenderBox;
    final own = context.findRenderObject()! as RenderBox;
    setState(() {
      _index = index;
      _hole = (own.globalToLocal(box.localToGlobal(Offset.zero)) & box.size)
          .inflate(6);
    });
  }

  void _next() => _index + 1 == widget.stops.length
      ? widget.onDone()
      : _show(_index + 1);

  @override
  Widget build(BuildContext context) {
    final hole = _hole;
    if (hole == null) return const SizedBox.expand();
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final stop = widget.stops[_index];
    final last = _index + 1 == widget.stops.length;
    // The explanation goes on whichever side has more room.
    final below = size.height - hole.bottom > hole.top;
    final room = below
        ? size.height - hole.bottom - 14 - pad.bottom - 8
        : hole.top - 14 - pad.top - 8;
    // With very large text neither side may fit; then it covers the bottom.
    final fits = room >= 220;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (_, __) => widget.onDone(),
      child: Material(
        type: MaterialType.transparency,
        child: Stack(children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _next,
              child: TweenAnimationBuilder<Rect?>(
                tween: RectTween(end: hole),
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                builder: (_, r, __) => CustomPaint(painter: _HolePainter(r!)),
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            top: fits && below ? hole.bottom + 14 : null,
            bottom: !fits
                ? pad.bottom + 12
                : below
                    ? null
                    : size.height - hole.top + 14,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: fits ? room : size.height * .6),
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 18, 12, 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22)),
                child: SingleChildScrollView(
                  child: Semantics(
                    liveRegion: true,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${_index + 1} of ${widget.stops.length}',
                            style: AppText.meta),
                        const SizedBox(height: 4),
                        Text(stop.title, style: AppText.section),
                        const SizedBox(height: 4),
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Text(stop.text, style: AppText.body)),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: OverflowBar(
                            alignment: last
                                ? MainAxisAlignment.end
                                : MainAxisAlignment.spaceBetween,
                            overflowAlignment: OverflowBarAlignment.end,
                            children: [
                              if (!last)
                                TextButton(
                                    onPressed: widget.onDone,
                                    child: const Text('Skip tour')),
                              FilledButton(
                                  onPressed: _next,
                                  child: Text(last ? 'Start my day' : 'Next')),
                            ]),
                        ),
                      ]),
                  ),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _HolePainter extends CustomPainter {
  _HolePainter(this.hole);
  final Rect hole;
  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(hole, const Radius.circular(26));
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRRect(r),
      Paint()..color = const Color(0xC70B1522));
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = AppColors.amber);
  }

  @override
  bool shouldRepaint(_HolePainter old) => old.hole != hole;
}
