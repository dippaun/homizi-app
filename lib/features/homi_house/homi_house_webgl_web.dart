import 'dart:js_interop';

/// The browser can host the Three.js house. A missing WebGL context still
/// falls back; the page reports that through [onStatus].
const bool homiHouseWebglHost = true;

void mountHomiHouse(
  Object element,
  String json,
  void Function(String bedId) onBed,
  void Function(String roomId) onAddBed,
  void Function(String status) onStatus,
) {
  _homiziMountHomiHouse(
    element as JSAny,
    json.toJS,
    ((JSString id) => onBed(id.toDart)).toJS,
    ((JSString id) => onAddBed(id.toDart)).toJS,
    ((JSString status) => onStatus(status.toDart)).toJS,
  );
}

void updateHomiHouse(Object element, String json) {
  _homiziUpdateHomiHouse(element as JSAny, json.toJS);
}

void disposeHomiHouse(Object element) {
  _homiziDisposeHomiHouse(element as JSAny);
}

@JS('homiziMountHomiHouse')
external void _homiziMountHomiHouse(
  JSAny element,
  JSString json,
  JSFunction onBed,
  JSFunction onAddBed,
  JSFunction onStatus,
);

@JS('homiziUpdateHomiHouse')
external void _homiziUpdateHomiHouse(JSAny element, JSString json);

@JS('homiziDisposeHomiHouse')
external void _homiziDisposeHomiHouse(JSAny element);
