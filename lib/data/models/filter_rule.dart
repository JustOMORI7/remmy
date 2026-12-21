import '../../core/utils/json.dart';

/// One user-defined feed filter rule (Filters 2.0).
///
/// Types:
/// - [FilterRuleType.community]: hide a whole community (server block
///   when signed in, mirrored locally).
/// - [FilterRuleType.person]: hide a person's posts and comments
///   (server block when signed in, mirrored locally).
/// - [FilterRuleType.keyword]: case-insensitive substring match.
/// - [FilterRuleType.regex]: regular-expression match.
///
/// Keyword/regex rules carry a [target] (posts/comments/both, default
/// both) so one rule never needs duplicating. Matching semantics:
/// posts match against title+body; comments match against their own
/// body, and a matching comment hides its whole subtree.
enum FilterRuleType { community, person, keyword, regex }

enum FilterRuleTarget { posts, comments, both }

class FilterRule {
  const FilterRule({
    required this.id,
    required this.type,
    this.communityId,
    this.communityName = '',
    this.communityTitle = '',
    this.communityIcon,
    this.personId,
    this.personName = '',
    this.personAvatar,
    this.pattern = '',
    this.target = FilterRuleTarget.both,
  });

  /// Stable unique id (timestamp+random suffix at creation).
  final String id;
  final FilterRuleType type;

  // Community rules.
  final int? communityId;
  final String communityName;
  final String communityTitle;
  final String? communityIcon;

  // Person rules.
  final int? personId;
  final String personName;
  final String? personAvatar;

  // Keyword/regex rules: the keyword text or regex pattern.
  final String pattern;
  final FilterRuleTarget target;

  bool get appliesToPosts => target != FilterRuleTarget.comments;
  bool get appliesToComments => target != FilterRuleTarget.posts;

  /// Display headline for list rows.
  String get displayTitle => switch (type) {
        FilterRuleType.community => 'c/$communityName',
        FilterRuleType.person => 'u/$personName',
        FilterRuleType.keyword => pattern,
        FilterRuleType.regex => pattern,
      };

  String? get displaySubtitle => switch (type) {
        FilterRuleType.community =>
          communityTitle.isEmpty || communityTitle == communityName
              ? null
              : communityTitle,
        FilterRuleType.person => null,
        FilterRuleType.keyword ||
        FilterRuleType.regex =>
          appliesToPosts && appliesToComments
              ? 'Posts & comments'
              : appliesToPosts
                  ? 'Posts only'
                  : 'Comments only',
      };

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'type': type.name,
        if (communityId != null) 'communityId': communityId,
        if (communityName.isNotEmpty) 'communityName': communityName,
        if (communityTitle.isNotEmpty) 'communityTitle': communityTitle,
        if (communityIcon != null) 'communityIcon': communityIcon,
        if (personId != null) 'personId': personId,
        if (personName.isNotEmpty) 'personName': personName,
        if (personAvatar != null) 'personAvatar': personAvatar,
        if (pattern.isNotEmpty) 'pattern': pattern,
        'target': target.name,
      };

  factory FilterRule.fromJson(JsonMap json) {
    final typeName = jsonStringOr(json['type'], '');
    final targetName = jsonStringOr(json['target'], 'both');
    return FilterRule(
      id: jsonStringOr(json['id'], ''),
      type: FilterRuleType.values.firstWhere(
        (t) => t.name == typeName,
        orElse: () => FilterRuleType.keyword,
      ),
      communityId: jsonIntOrNull(json['communityId']),
      communityName: jsonStringOr(json['communityName'], ''),
      communityTitle: jsonStringOr(json['communityTitle'], ''),
      communityIcon: _nonEmpty(jsonString(json['communityIcon'])),
      personId: jsonIntOrNull(json['personId']),
      personName: jsonStringOr(json['personName'], ''),
      personAvatar: _nonEmpty(jsonString(json['personAvatar'])),
      pattern: jsonStringOr(json['pattern'], ''),
      target: FilterRuleTarget.values.firstWhere(
        (t) => t.name == targetName,
        orElse: () => FilterRuleTarget.both,
      ),
    );
  }

  static String? _nonEmpty(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  /// Generates a unique rule id.
  static String newRuleId() {
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final rand =
        (stamp ^ (stamp >> 11) ^ (stamp << 7)).toUnsigned(32).toRadixString(16);
    return 'r$stamp$rand';
  }
}

/// Compiled, ready-to-match view of one keyword/regex rule. Compilation
/// happens once (on load/change), never per post.
class CompiledTextRule {
  const CompiledTextRule({
    required this.rule,
    this.regex,
    this.lowerPattern = '',
  });

  final FilterRule rule;
  final RegExp? regex;
  final String lowerPattern;

  bool matchesPosts(String title, String body) =>
      rule.appliesToPosts && _matches('$title\n$body');

  bool matchesComment(String content) =>
      rule.appliesToComments && _matches(content);

  bool _matches(String text) {
    if (rule.type == FilterRuleType.regex) {
      final re = regex;
      return re != null && re.hasMatch(text);
    }
    return text.toLowerCase().contains(lowerPattern);
  }
}

/// Compiles a keyword/regex rule. Returns null for an invalid regex
/// (callers validate at creation; stored invalid rules are skipped).
CompiledTextRule? compileTextRule(FilterRule rule) {
  if (rule.type == FilterRuleType.regex) {
    try {
      return CompiledTextRule(rule: rule, regex: RegExp(rule.pattern));
    } on FormatException {
      return null;
    }
  }
  return CompiledTextRule(
    rule: rule,
    lowerPattern: rule.pattern.toLowerCase(),
  );
}

/// Validates a regex pattern; returns an error message key or null.
String? validateRegexPattern(String pattern) {
  if (pattern.trim().isEmpty) return 'empty';
  if (pattern.length > 500) return 'tooLong';
  try {
    RegExp(pattern);
    return null;
  } on FormatException {
    return 'invalid';
  }
}
