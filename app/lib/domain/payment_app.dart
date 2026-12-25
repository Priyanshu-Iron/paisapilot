import 'entry.dart';

/// A payment app on the person's phone, with the name Android gave it.
///
/// Apps the person picks are kept in the encrypted ledger so that Paid via can offer them.
/// Nothing that is sent has a field for one. Being listed here doesn't let an app's alerts be read.
class PaymentApp {
  const PaymentApp._(this.package, this.name);

  /// Null unless [package] is an Android package name and [name] has something to show.
  static PaymentApp? of(Object? package, Object? name) {
    if (package is! String || package.length > 255 || !_package.hasMatch(package)) return null;
    final clean = cleanAppName(name);
    return clean == null ? null : PaymentApp._(package, clean);
  }

  /// Null for anything [toJson] can't have written.
  static PaymentApp? fromJson(Object? json) =>
      json is Map<Object?, Object?> ? of(json['package'], json['name']) : null;

  static final _package = RegExp(r'^[A-Za-z][A-Za-z0-9_]*(?:\.[A-Za-z][A-Za-z0-9_]*)+$');

  final String package;

  /// Always clean. See [cleanAppName].
  final String name;

  Map<String, dynamic> toJson() => {'package': package, 'name': name};
}

/// The names of [apps] to offer under Paid via, besides the built-in ones.
///
/// Two apps can have the same name, or one of the built-in names. Each is offered only once.
List<String> paidViaNames(Iterable<PaymentApp> apps) {
  final taken = {for (final platform in PaymentPlatform.values) platform.label.toLowerCase()};
  return [
    for (final app in apps)
      if (taken.add(app.name.toLowerCase())) app.name,
  ];
}
