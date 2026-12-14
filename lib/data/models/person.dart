import '../../core/utils/json.dart';

class Person {
  const Person({
    required this.id,
    required this.name,
    this.displayName,
    this.avatar,
    this.bio,
    this.banner,
    this.matrixUserId,
    this.actorId = '',
    this.isBot = false,
    this.isLocal = false,
    this.published,
  });

  final int id;
  final String name;
  final String? displayName;
  final String? avatar;
  final String? bio;
  final String? banner;
  final String? matrixUserId;
  final String actorId;
  final bool isBot;
  final bool isLocal;
  final DateTime? published;

  String get displayNameOrName {
    final display = displayName?.trim();
    return display == null || display.isEmpty ? name : display;
  }

  String get handle => '@$name';

  String get instanceLabel {
    final uri = Uri.tryParse(actorId);
    return uri?.host ?? '';
  }

  factory Person.fromJson(JsonMap json) {
    return Person(
      id: jsonInt(json['id']),
      name: jsonStringOr(json['name'], 'unknown'),
      displayName: jsonString(json['display_name']),
      avatar: _nonEmpty(jsonString(json['avatar'])),
      bio: _nonEmpty(jsonString(json['bio'])),
      banner: _nonEmpty(jsonString(json['banner'])),
      matrixUserId: _nonEmpty(jsonString(json['matrix_user_id'])),
      actorId: jsonStringOr(json['actor_id'], ''),
      isBot: jsonBool(json['bot_account']),
      isLocal: jsonBool(json['local']),
      published: jsonDate(json['published']),
    );
  }

  static String? _nonEmpty(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}

class PersonCounts {
  const PersonCounts({this.postCount = 0, this.commentCount = 0});

  final int postCount;
  final int commentCount;

  factory PersonCounts.fromJson(JsonMap json) {
    return PersonCounts(
      postCount: jsonInt(json['post_count']),
      commentCount: jsonInt(json['comment_count']),
    );
  }
}

class PersonView {
  const PersonView({
    required this.person,
    required this.counts,
    this.isAdmin = false,
  });

  final Person person;
  final PersonCounts counts;
  final bool isAdmin;

  factory PersonView.fromJson(JsonMap json) {
    return PersonView(
      person: Person.fromJson(jsonMap(json['person'])),
      counts: PersonCounts.fromJson(jsonMap(json['counts'])),
      isAdmin: jsonBool(json['is_admin']),
    );
  }
}
