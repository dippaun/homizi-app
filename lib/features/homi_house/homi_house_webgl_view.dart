import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:homizi/features/homi_house/homi_house_models.dart';
import 'package:homizi/features/homi_house/homi_house_scene.dart';
import 'package:homizi/features/homi_house/homi_house_webgl.dart';

/// Cutaway house drawn by Three.js in the page. [fallback] is the tilted
/// plan, shown when the scripts or WebGL cannot run.
class HomiHouseWebglView extends StatefulWidget {
  const HomiHouseWebglView({
    required this.house,
    required this.fallback,
    this.onBed,
    this.onAddBed,
    this.editing = false,
    this.highlightUserId,
    super.key,
  });

  final HomiHouse house;
  final Widget fallback;
  final ValueChanged<HomiBed>? onBed;
  final ValueChanged<HomiRoom>? onAddBed;
  final bool editing;
  final String? highlightUserId;

  @override
  State<HomiHouseWebglView> createState() => _HomiHouseWebglViewState();
}

class _HomiHouseWebglViewState extends State<HomiHouseWebglView> {
  Object? _element;
  Timer? _giveUp;
  String _json = '';
  var _ready = false;
  var _failed = false;

  String _payload() => jsonEncode(
    homiHouseSceneSpec(
      widget.house,
      editing: widget.editing,
      highlightUserId: widget.highlightUserId,
    ),
  );

  void _onBed(String id) {
    for (final bed in widget.house.beds) {
      if (bed.id == id) {
        widget.onBed?.call(bed);
        return;
      }
    }
  }

  void _onAdd(String id) {
    for (final room in widget.house.rooms) {
      if (room.id == id) {
        widget.onAddBed?.call(room);
        return;
      }
    }
  }

  void _status(String status) {
    if (!mounted || _failed) {
      return;
    }
    if (status == 'ready') {
      _giveUp?.cancel();
      if (!_ready) {
        setState(() => _ready = true);
      }
      return;
    }
    _fail();
  }

  void _fail() {
    if (_failed) {
      return;
    }
    _giveUp?.cancel();
    final element = _element;
    _element = null;
    if (element != null) {
      disposeHomiHouse(element);
    }
    if (mounted) {
      setState(() => _failed = true);
    }
  }

  void _onElement(Object element) {
    if (!mounted || _failed) {
      disposeHomiHouse(element);
      return;
    }
    if (!identical(_element, element) && _element != null) {
      disposeHomiHouse(_element!);
    }
    _element = element;
    _json = _payload();
    try {
      mountHomiHouse(element, _json, _onBed, _onAdd, _status);
    } on Object {
      _fail();
      return;
    }
    _giveUp ??= Timer(const Duration(seconds: 20), () {
      if (mounted && !_ready && !_failed) {
        _fail();
      }
    });
  }

  @override
  void didUpdateWidget(covariant HomiHouseWebglView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final element = _element;
    if (_failed || element == null) {
      return;
    }
    final next = _payload();
    if (next == _json) {
      return;
    }
    _json = next;
    updateHomiHouse(element, next);
  }

  @override
  void dispose() {
    _giveUp?.cancel();
    final element = _element;
    _element = null;
    if (element != null) {
      disposeHomiHouse(element);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed || !kIsWeb || !homiHouseWebglHost) {
      return widget.fallback;
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final screenH = MediaQuery.sizeOf(context).height;
        final wide = width >= 720;
        final preferred = wide
            ? (width * 0.68).clamp(420.0, 580.0)
            : (width / 1.12).clamp(240.0, 390.0);
        final height = preferred < screenH * (wide ? 0.72 : 0.5)
            ? preferred
            : screenH * (wide ? 0.72 : 0.5);
        final open = widget.house.bedsOpen;
        final taken = widget.house.bedsTotal - open;
        return Semantics(
          container: true,
          label:
              '${widget.house.name}. 3D cutaway home. $taken beds taken, $open open.',
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: ColoredBox(
              color: const Color(0xFF101114),
              child: SizedBox(
                width: width,
                height: height,
                child: HtmlElementView.fromTagName(
                  key: ValueKey('homi-webgl-${widget.house.id}'),
                  tagName: 'div',
                  onElementCreated: _onElement,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
