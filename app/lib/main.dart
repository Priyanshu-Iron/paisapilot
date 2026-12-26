// The device build needs SQLite and the key store. The browser build must not contain either.
import 'launch.dart';
import 'launch_device.dart' if (dart.library.js_interop) 'launch_demo.dart';

Future<void> main() async {
  ensureBinding();
  showFontLicense();
  await launch();
}
