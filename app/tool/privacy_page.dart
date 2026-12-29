import 'dart:convert';
import 'dart:io';

import 'package:paisapilot/privacy_policy.dart';

/// Writes the website's privacy page from the policy in the app. Run it from `app/` after a change:
/// `dart run tool/privacy_page.dart`
void main() => File('../site/public/privacy/index.html').writeAsStringSync(privacyPage());

String privacyPage() =>
    '''
<!doctype html>
<!-- Written by app/tool/privacy_page.dart from app/lib/privacy_policy.dart. Change it there. -->
<html lang="en-IN">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Privacy policy — PaisaPilot</title>
  <meta name="description" content="What PaisaPilot reads, keeps on your phone and sends, who receives it, how long it’s kept, and how to say no.">
  <meta name="theme-color" content="#fafaf6">
  <meta name="robots" content="index,follow">
  <link rel="canonical" href="https://priyanshu-iron.github.io/paisapilot/privacy/">
  <link rel="alternate" hreflang="en-IN" href="https://priyanshu-iron.github.io/paisapilot/privacy/">
  <link rel="icon" type="image/png" href="../assets/favicon.png">
  <link rel="stylesheet" href="../style.css">
</head>
<body id="top">
  <a class="skip" href="#main">Skip to content</a>
  <header class="wrap">
    <a class="brand" href="../"><img src="../assets/mark.png" width="40" height="40" alt="">PaisaPilot</a>
    <nav aria-label="Language">
      <a href="#en" lang="en">English</a>
      <a href="#hi" lang="hi">हिन्दी</a>
    </nav>
  </header>
  <main id="main" class="wrap policy">
${_policy('en', 'Privacy policy', policyDated(hindi: false), englishPolicy, 'h1')}
${_policy('hi', 'प्राइवेसी पॉलिसी', policyDated(hindi: true), hindiPolicy, 'h2')}
  </main>
  <footer class="wrap">
    <a class="link" href="../">Back to PaisaPilot</a>
    <a class="link" href="https://github.com/Priyanshu-Iron/paisapilot">View on GitHub</a>
  </footer>
</body>
</html>
''';

/// The page has one main heading, so the second language starts one level down.
String _policy(
  String lang,
  String title,
  String dated,
  List<PolicySection> sections,
  String heading,
) {
  final lines = [
    '    <article id="$lang" lang="$lang" aria-labelledby="$lang-title">',
    '      <$heading id="$lang-title">$title</$heading>',
    '      <p class="note">${_html(dated)}</p>',
  ];
  final under = heading == 'h1' ? 'h2' : 'h3';
  for (final section in sections) {
    lines.add('      <$under>${_html(section.title)}</$under>');
    var listing = false;
    for (final line in section.text) {
      final item = line.startsWith('• ');
      if (item != listing) lines.add(item ? '      <ul>' : '      </ul>');
      listing = item;
      lines.add(
        item ? '        <li>${_html(line.substring(2))}</li>' : '      <p>${_html(line)}</p>',
      );
    }
    if (listing) lines.add('      </ul>');
  }
  return [...lines, '    </article>'].join('\n');
}

String _html(String text) => const HtmlEscape(HtmlEscapeMode.element)
    .convert(text)
    // Only the pages people are sent to. The address of Sarvam's API isn't one.
    .replaceAllMapped(
      RegExp(r'(?:www\.sarvam\.ai|github\.com)/[\w/-]+'),
      (m) => '<a href="https://${m[0]}">${m[0]}</a>',
    );
