{{flutter_js}}
{{flutter_build_config}}

window.addEventListener("flutter-first-frame", () => {
  document.getElementById("app-loading")?.remove();
}, { once: true });

// Keep Flutter inside its own element so the page's Back to Home link stays outside the app.
_flutter.loader.load({
  config: {
    hostElement: document.getElementById("flutter-app"),
  },
});
