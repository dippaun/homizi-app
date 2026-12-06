import 'page_reload_stub.dart'
    if (dart.library.js_interop) 'page_reload_web.dart'
    as impl;

/// Web: reloads the app at its start page so no in-memory state from the
/// previous account survives. Other platforms do nothing.
void reloadAppAfterSignOut() => impl.reloadAppAfterSignOut();
