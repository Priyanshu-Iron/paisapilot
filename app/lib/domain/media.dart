import 'dart:typed_data';

enum MediaKind {
  png('image/png'),
  jpg('image/jpeg'),
  pdf('application/pdf');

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
    bool starts(List<int> with_) =>
        bytes.length >= with_.length && with_.indexed.every((b) => bytes[b.$1] == b.$2);
    final kind = switch (null) {
      _ when starts(const [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]) => MediaKind.png,
      _ when starts(const [0xff, 0xd8, 0xff]) => MediaKind.jpg,
      _ when starts(const [0x25, 0x50, 0x44, 0x46, 0x2d]) => MediaKind.pdf,
      _ => null,
    };
    return kind == null ? null : MediaFile._(bytes, kind);
  }
}
