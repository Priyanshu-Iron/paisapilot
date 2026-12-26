import 'dart:convert';

import 'entry.dart';
import 'money.dart';
import 'purpose_hints.dart';

/// Something made up that a computer voice says in a bundled recording.
sealed class VoiceClip {
  const VoiceClip._(this.code, this.label, this.language, this.recording);
  final String code;
  final String label;
  final String language;

  /// The file name of the bundled recording.
  final String recording;

  bool get isHindi => language == 'hi-IN';

  /// Exactly what is said.
  String get words;

  /// The full request body. What is previewed is this string, and this string is what is sent.
  String get body;
}

/// A made-up sentence to turn into an expense.
final class VoiceSample extends VoiceClip {
  const VoiceSample._(
    super.code,
    super.label,
    super.language,
    super.recording,
    this.words,
    this.written,
  ) : super._();
  @override
  final String words;

  /// The same sentence typed in English, for when Saaras isn't asked.
  final String written;

  @override
  String get body => jsonEncode({'sample': code});
}

/// A prepared explanation to read aloud.
final class VoicePassage extends VoiceClip {
  const VoicePassage._(super.code, super.label, super.language, super.recording, this.words)
    : super._();
  @override
  final String words;

  @override
  String get body => jsonEncode({'passage': code});
}

/// What a sentence seems to say was spent. Nothing is recorded until the person saves it.
final class ExpenseDraft {
  const ExpenseDraft(this.merchant, this.amountPaise, this.category);
  final String merchant;
  final int amountPaise;
  final Category? category;
}

/// Everything the voice demo can send or say, read from the shared list.
final class VoiceCatalog {
  VoiceCatalog._(this.samples, this.passages, this._places, this._maxPaise, this._maxTranscript);

  factory VoiceCatalog.fromJson(Map<String, dynamic> json) {
    List<T> items<T>(String group, T Function(String Function(String) text) read) =>
        List.unmodifiable([
          for (final item in (json[group] as List<dynamic>).cast<Map<String, dynamic>>())
            read((key) => item[key] as String),
        ]);
    return VoiceCatalog._(
      items(
        'samples',
        (t) => VoiceSample._(
          t('code'),
          t('label'),
          t('language'),
          t('recording'),
          t('spoken'),
          t('written'),
        ),
      ),
      items(
        'passages',
        (t) => VoicePassage._(t('code'), t('label'), t('language'), t('recording'), t('text')),
      ),
      (json['places'] as List<dynamic>).cast<String>(),
      (json['max_rupees'] as int) * 100,
      json['max_transcript'] as int,
    );
  }

  final List<VoiceSample> samples;
  final List<VoicePassage> passages;
  final List<String> _places;
  final int _maxPaise;
  final int _maxTranscript;

  static final _control = RegExp(r'[\x00-\x1f\x7f-\x9f\u2028\u2029]');
  static final _spent = RegExp(r'\b(paid|spent|gave)\b');

  /// Words that mean the money may not have been spent.
  static final _doubt = RegExp(
    r"\b(not|never|no|didn|don|haven|hasn|won|if|will|should|failed|cancell?ed|refund(ed)?|received|got)\b",
  );
  static final _number = RegExp(r'\d[\d,]*(?:\.\d+)?');
  static final _amount = RegExp(
    r'(?:₹|\brs\.?|\binr|\brupees)\s*(\d[\d,]*(?:\.\d+)?)|(\d[\d,]*(?:\.\d+)?)\s*(?:rupees?\b|rs\b|inr\b)',
  );

  /// Whether an answer is one short line of ordinary text.
  bool isTranscript(String text) =>
      text.trim().isNotEmpty && text.length <= _maxTranscript && !text.contains(_control);

  /// The expense in a sentence, or null unless it clearly says one amount was paid at one of
  /// the made-up places. Runs on this device, on a live transcript and the written version alike.
  ExpenseDraft? draftFrom(String text, PurposeHints hints) {
    if (!isTranscript(text)) return null;
    final said = _plain(text);
    if (!_spent.hasMatch(said) || _doubt.hasMatch(said)) return null;

    final amounts = _amount.allMatches(said).toList();
    if (amounts.length != 1 || _number.allMatches(said).length != 1) return null;
    final paise = parseRupees(amounts.single[1] ?? amounts.single[2]!);
    if (paise == null || paise > _maxPaise) return null;

    final words = ' ${said.replaceAll(RegExp('[^a-z0-9]+'), ' ')} ';
    final places = _places.where((p) => words.contains(' ${_plain(p)} ')).toList();
    if (places.length != 1) return null;
    return ExpenseDraft(places.single, paise, hints.localCategory(places.single));
  }

  static String _plain(String text) =>
      text.toLowerCase().replaceAll('é', 'e').replaceAll('e\u0301', 'e').replaceAll('’', "'");
}
