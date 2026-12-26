import 'dart:typed_data';

enum MediaKind {
  png('image/png'),
  jpg('image/jpeg'),
  pdf('application/pdf'),
  m4a('audio/mp4'),
  webm('audio/webm'),
  ogg('audio/ogg');

  const MediaKind(this.mime);
  final String mime;
}

/// A file the person picked or shared, without its name, which can say who was paid.
class MediaFile {
  const MediaFile._(this.bytes, this.kind);

  final Uint8List bytes;
  final MediaKind kind;

  /// Judged by the first bytes, as the gateway does. Null if it isn't a kind Sarvam reads.
  static MediaFile? tryRead(Uint8List bytes) {
    bool starts(List<int> with_) => _has(bytes, 0, with_);
    final kind = switch (null) {
      _ when starts(const [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]) => MediaKind.png,
      _ when starts(const [0xff, 0xd8, 0xff]) => MediaKind.jpg,
      _ when starts(const [0x25, 0x50, 0x44, 0x46, 0x2d]) => MediaKind.pdf,
      _ => null,
    };
    return kind == null ? null : MediaFile._(bytes, kind);
  }

  /// A recording this app made: M4A on a phone and in Safari, WebM or Ogg in other browsers.
  static MediaFile? tryReadAudio(Uint8List bytes) {
    final kind = switch (null) {
      _ when _has(bytes, 4, const [0x66, 0x74, 0x79, 0x70]) => MediaKind.m4a,
      _ when _has(bytes, 0, const [0x1a, 0x45, 0xdf, 0xa3]) => MediaKind.webm,
      _ when _has(bytes, 0, const [0x4f, 0x67, 0x67, 0x53]) => MediaKind.ogg,
      _ => null,
    };
    return kind == null ? null : MediaFile._(bytes, kind);
  }

  static bool _has(Uint8List bytes, int from, List<int> marks) =>
      bytes.length >= from + marks.length && marks.indexed.every((m) => bytes[from + m.$1] == m.$2);
}
