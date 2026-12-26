import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:paisapilot/capture/device_recorder.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a recording that was cut off when the app closed is deleted at the next start', () async {
    final cache = Directory.systemTemp.createTempSync('recorder');
    addTearDown(() => cache.deleteSync(recursive: true));
    final left = File('${cache.path}/recap.m4a')..writeAsBytesSync([1, 2, 3]);
    final other = File('${cache.path}/other')..writeAsBytesSync([1]);
    await DeviceRecorder.forget(cache);
    expect((left.existsSync(), other.existsSync()), (false, true));
    await DeviceRecorder.forget(cache);
  });
}
