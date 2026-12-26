import '../capture/extract_reader.dart';
import '../domain/media.dart';
import 'connection.dart';

sealed class CaptureOutcome<T> {
  const CaptureOutcome();
}

/// What Sarvam read. Nothing in the ledger has changed.
class CaptureAnswer<T> extends CaptureOutcome<T> {
  const CaptureAnswer(this.value);
  final T value;
}

class CaptureFailed<T> extends CaptureOutcome<T> {
  const CaptureFailed(this.problem);
  final AiProblem problem;
}

/// The connection ended while the answer was on its way.
class CaptureStale<T> extends CaptureOutcome<T> {
  const CaptureStale();
}

/// Sends files the person has just approved, by whichever route they chose.
class CaptureClient {
  CaptureClient(this._route, {this.timeout = const Duration(minutes: 4)});

  final Connection _route;

  /// A sleeping gateway takes a minute to wake, and Sarvam up to three to read ten pages.
  final Duration timeout;

  // The same as `limits` in `shared/capture.json`.
  static const maxPages = 10;
  static const maxFileBytes = 5 * 1024 * 1024;
  static const maxTotalBytes = 20 * 1024 * 1024;

  /// What stops [files] from being sent, or null.
  static AiProblem? problemWith(List<MediaFile> files) {
    if (files.length > maxPages) return AiProblem.tooManyPages;
    final total = files.fold(0, (sum, file) => sum + file.bytes.length);
    return total > maxTotalBytes || files.any((f) => f.bytes.length > maxFileBytes)
        ? AiProblem.tooLarge
        : null;
  }

  /// Sarvam merges the files of a [ExtractKind.receipt] into one payment, so send one at a time.
  Future<CaptureOutcome<Extracted>> extract(ExtractKind kind, List<MediaFile> files) async {
    if (problemWith(files) case final problem?) return CaptureFailed(problem);
    final started = _route.session;
    final outcome = await _route.postForm<CaptureOutcome<Extracted>>(
      '/v1/extract',
      fields: {'kind': kind.name},
      files: files,
      timeout: timeout,
      read: (answer) => switch (answer) {
        {
          'result': final Map<String, Object?> result,
          'annotations': final Map<String, Object?> annotations,
          'pages': final int pages,
        } =>
          CaptureAnswer(
            Extracted(kind: kind, result: result, annotations: annotations, pages: pages),
          ),
        _ => null,
      },
      failed: CaptureFailed.new,
    );
    return identical(started, _route.session) ? outcome : const CaptureStale();
  }
}
