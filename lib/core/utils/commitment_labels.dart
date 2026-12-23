import '../../data/local/app_database.dart';
import 'text_clean.dart';

abstract final class SpayLaterTitle {
  static const List<String> tags = [
    'Tech',
    'Fashion',
    'Self-Care',
    'Home',
    'Study',
    'Other',
  ];

  static String compose(String tag, String name) {
    final cleanedName = cleanLabel(name);
    return '$tag · $cleanedName';
  }

  static ({String? tag, String name}) parse(String title) {
    final trimmed = title.trim();
    for (final tag in tags) {
      final prefix = '$tag · ';
      if (trimmed.startsWith(prefix)) {
        return (tag: tag, name: cleanLabel(trimmed.substring(prefix.length)));
      }
      if (trimmed == '$tag ·') {
        return (tag: tag, name: '');
      }
    }
    if (containsEmoji(trimmed)) {
      final cleaned = cleanLabel(trimmed);
      for (final tag in tags) {
        if (cleaned == tag) {
          return (tag: tag, name: '');
        }
        if (cleaned.startsWith('$tag ')) {
          return (tag: tag, name: cleaned.substring(tag.length).trim());
        }
      }
      return (tag: null, name: cleaned);
    }
    return (tag: null, name: cleanLabel(trimmed));
  }
}

abstract final class CommitmentLabels {
  static String display(CommitmentsTableData c) {
    if (c.type.toLowerCase() == 'spaylater') {
      final parsed = SpayLaterTitle.parse(c.title);
      if (parsed.name.isNotEmpty) return parsed.name;
      if (parsed.tag != null) return parsed.tag!;
    }
    return cleanLabel(c.title);
  }
}
