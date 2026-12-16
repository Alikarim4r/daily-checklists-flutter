{{flutter_js}}
{{flutter_build_config}}

// CheckIn uses its own offline outbox. Do not register Flutter's generated
// worker: its retirement handler can navigate the page during startup.
_flutter.loader.load();
