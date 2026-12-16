{{flutter_js}}
{{flutter_build_config}}

// CheckAdmin does not use Flutter's generated service worker. Recent Flutter
// releases ship it as a retirement worker that unregisters itself and then
// navigates every open tab, which reloads the page and can drop unsaved edits.
_flutter.loader.load();
