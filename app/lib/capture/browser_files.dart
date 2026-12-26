import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import '../assistant/capture_client.dart';
import 'shared_intake.dart';

/// Opens the browser's own file chooser. Empty if the person closed it.
Future<List<RawFile>> chooseInBrowser() async {
  final chosen = Completer<void>();
  void done(web.Event _) => chosen.isCompleted ? null : chosen.complete();
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..multiple = true
    ..accept = 'image/png,image/jpeg'
    ..hidden = true.toJS
    ..addEventListener('change', done.toJS)
    ..addEventListener('cancel', done.toJS);
  // Safari can forget an element that isn't on the page.
  web.document.body!.append(input);
  try {
    input.click();
    await chosen.future;
    return await _read(input.files);
  } finally {
    input.remove();
  }
}

/// Files dropped anywhere on the page. Without this, the browser would leave the page to show them.
void listenForDrops(void Function(List<RawFile> files) onDrop) {
  web.document
    ..addEventListener('dragover', ((web.Event event) => event.preventDefault()).toJS)
    ..addEventListener(
      'drop',
      ((web.DragEvent event) {
        event.preventDefault();
        unawaited(
          _read(event.dataTransfer?.files).then((files) {
            if (files.isNotEmpty) onDrop(files);
          }),
        );
      }).toJS,
    );
}

/// Leaves out what is too big or too many, and says so, before it is in memory.
Future<List<RawFile>> _read(web.FileList? list) async {
  final files = <RawFile>[];
  for (var i = 0; i < (list?.length ?? 0); i++) {
    final file = list!.item(i)!;
    final tooBig = file.size > CaptureClient.maxFileBytes;
    files.add((
      bytes: tooBig || i >= CaptureClient.maxPages
          ? null
          : (await file.arrayBuffer().toDart).toDart.asUint8List(),
      name: file.name,
      modifiedAt: DateTime.fromMillisecondsSinceEpoch(file.lastModified, isUtc: true),
      tooBig: tooBig,
    ));
  }
  return files;
}
