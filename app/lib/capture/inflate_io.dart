import 'dart:io';
import 'dart:typed_data';

/// Whether this build can unpack Excel files.
const canInflate = true;

/// Unpacks raw deflate. Null if it is damaged, or gives more than [most] bytes.
Uint8List? inflate(Uint8List packed, {required int most}) {
  final filter = RawZLibFilter.inflateFilter(raw: true);
  final out = BytesBuilder(copy: false);

  /// False once there is too much.
  bool drain({required bool end}) {
    for (;;) {
      final chunk = filter.processed(flush: false, end: end);
      if (chunk == null || chunk.isEmpty) return true;
      out.add(chunk);
      if (out.length > most) return false;
    }
  }

  try {
    const step = 64 * 1024;
    for (var at = 0; at < packed.length; at += step) {
      filter.process(packed, at, at + step > packed.length ? packed.length : at + step);
      if (!drain(end: false)) return null;
    }
    if (!drain(end: true)) return null;
  } on FormatException {
    return null;
  }
  return out.takeBytes();
}
