final _emojiRegex = RegExp(
  r'[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}\u{FE0F}\u{200D}\u{20E3}\u{E0020}-\u{E007F}]',
  unicode: true,
);
final _whitespaceRegex = RegExp(r'\s+');

bool containsEmoji(String s) => _emojiRegex.hasMatch(s);

String cleanLabel(String s) {
  return s.replaceAll(_emojiRegex, '').replaceAll(_whitespaceRegex, ' ').trim();
}
