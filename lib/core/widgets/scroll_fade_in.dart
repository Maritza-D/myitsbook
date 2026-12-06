import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Animasi fade-in on scroll yang benar-benar memantau posisi viewport
/// [Scrollable] terdekat. Item di bawah layar tetap tersembunyi sampai
/// benar-benar masuk viewport, lalu muncul halus dengan fade + glide naik +
/// scale tipis, dan dapat berulang saat digulir kembali dari bawah.
/// Otomatis nonaktif saat pengguna mengaktifkan Remove Animations di perangkat.
class ScrollFadeIn extends StatefulWidget {
  const ScrollFadeIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 520),
    this.offsetY = 28,
    this.beginScale = 0.955,
    this.replay = true,
  });

  final Widget child;
  final Duration delay;
  final Duration duration;
  final double offsetY;
  final double beginScale;
  final bool replay;

  @override
  State<ScrollFadeIn> createState() => _ScrollFadeInState();
}

class _ScrollFadeInState extends State<ScrollFadeIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  late final Animation<double> _motion = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutQuart,
  );
  late final Animation<double> _opacity = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.0, 0.82, curve: Curves.easeOut),
  );

  ScrollableState? _scrollable;
  ScrollPosition? _scrollPosition;
  Timer? _delayTimer;
  bool _shown = false;
  bool _disableAnimations = false;
  bool _checkScheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (_disableAnimations) {
      _detachScrollListener();
      _delayTimer?.cancel();
      _controller.value = 1;
      _shown = true;
      return;
    }

    final nextScrollable = Scrollable.maybeOf(context);
    final nextPosition = nextScrollable?.position;
    if (nextPosition != _scrollPosition) {
      _detachScrollListener();
      _scrollable = nextScrollable;
      _scrollPosition = nextPosition;
      _scrollPosition?.addListener(_scheduleVisibilityCheck);
    }

    if (TickerMode.valuesOf(context).enabled) {
      _scheduleVisibilityCheck();
    }
  }

  @override
  void didUpdateWidget(covariant ScrollFadeIn oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
  }

  void _detachScrollListener() {
    _scrollPosition?.removeListener(_scheduleVisibilityCheck);
    _scrollPosition = null;
    _scrollable = null;
  }

  void _scheduleVisibilityCheck() {
    if (!mounted || _checkScheduled) return;
    _checkScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkScheduled = false;
      _checkVisibility();
    });
  }

  void _checkVisibility() {
    if (!mounted ||
        _disableAnimations ||
        !TickerMode.valuesOf(context).enabled) {
      return;
    }

    final pos = _scrollPosition;
    if (pos == null) {
      _reveal(scrolled: false);
      return;
    }

    final ro = context.findRenderObject();
    if (ro is! RenderBox || !ro.hasSize || !ro.attached) return;

    final isHorizontal = pos.axis == Axis.horizontal;
    final scrollableRo = _scrollable?.context.findRenderObject();
    final double viewportStart;
    final double viewportEnd;
    if (scrollableRo is RenderBox &&
        scrollableRo.hasSize &&
        scrollableRo.attached) {
      final origin = scrollableRo.localToGlobal(Offset.zero);
      viewportStart = isHorizontal ? origin.dx : origin.dy;
      viewportEnd =
          viewportStart +
          (isHorizontal ? scrollableRo.size.width : scrollableRo.size.height);
    } else {
      final screen = MediaQuery.sizeOf(context);
      viewportStart = 0;
      viewportEnd = isHorizontal ? screen.width : screen.height;
    }

    final itemOrigin = ro.localToGlobal(Offset.zero);
    final itemStart = isHorizontal ? itemOrigin.dx : itemOrigin.dy;
    final itemExtent = isHorizontal ? ro.size.width : ro.size.height;
    final itemEnd = itemStart + itemExtent;

    final atEnd =
        !pos.hasContentDimensions ||
        pos.maxScrollExtent <= 0 ||
        pos.pixels >= pos.maxScrollExtent - 2;
    final triggerInset = atEnd ? 0.0 : math.min(24.0, itemExtent * 0.16);
    final inViewport =
        itemStart <= viewportEnd - triggerInset && itemEnd >= viewportStart + 4;

    if (inViewport) {
      if (!_shown) {
        final scrolled = pos.hasPixels && pos.pixels > 4;
        _reveal(scrolled: scrolled);
      }
    } else if (widget.replay && _shown && itemStart > viewportEnd + 16) {
      // Reset diam-diam di luar batas bawah layar agar animasi muncul lagi
      // ketika pengguna menggulir ke bawah kembali.
      _delayTimer?.cancel();
      _shown = false;
      _controller.value = 0;
    }
  }

  void _reveal({required bool scrolled}) {
    if (_shown) return;
    _shown = true;
    _delayTimer?.cancel();

    final effectiveDelay = scrolled
        ? Duration(milliseconds: widget.delay.inMilliseconds.clamp(0, 95))
        : widget.delay;

    if (effectiveDelay == Duration.zero) {
      _controller.forward();
    } else {
      _delayTimer = Timer(effectiveDelay, () {
        if (mounted && _shown) {
          _controller.forward();
        }
      });
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _detachScrollListener();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_disableAnimations) {
      return widget.child;
    }

    return FadeTransition(
      opacity: _opacity,
      child: AnimatedBuilder(
        animation: _motion,
        child: widget.child,
        builder: (context, child) {
          final v = _motion.value;
          final scale = widget.beginScale + (1 - widget.beginScale) * v;
          return Transform.translate(
            offset: Offset(0, widget.offsetY * (1 - v)),
            child: Transform.scale(
              scale: scale,
              alignment: Alignment.bottomCenter,
              child: child,
            ),
          );
        },
      ),
    );
  }
}
