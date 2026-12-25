{{flutter_js}}
{{flutter_build_config}}

// Keep Flutter inside its own element so the page's Back to Home link stays outside the app.
_flutter.loader.load({
  config: {
    hostElement: document.getElementById("flutter-app"),
  },
});
