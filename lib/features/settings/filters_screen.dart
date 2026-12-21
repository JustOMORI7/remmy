import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/community.dart';
import '../../data/models/enums.dart';
import '../../data/models/filter_rule.dart';
import '../../data/models/person.dart';
import '../../data/repositories/lemmy_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/avatars.dart';
import '../../widgets/state_views.dart';
import '../communities/communities_controller.dart';
import '../community/community_screen.dart';
import '../shell/remmy_app_bar.dart';
import '../shell/session_controller.dart';

enum _FiltersTab { communities, people, posts, comments }

/// Filters 2.0 management: communities, people, and keyword/regex rules
/// split into Posts / Comments sections. A "both" rule appears once in
/// each relevant section but is a single stored rule (no duplication).
class FiltersScreen extends StatefulWidget {
  const FiltersScreen({super.key});

  @override
  State<FiltersScreen> createState() => _FiltersScreenState();
}

class _FiltersScreenState extends State<FiltersScreen> {
  _FiltersTab _tab = _FiltersTab.communities;
  final Set<String> _busy = <String>{};

  void _pruneFeeds() {
    // Home feed prunes itself via its CommunitiesController listener.
  }

  Future<void> _remove(FilterRule rule) async {
    final l = AppLocalizations.of(context);
    setState(() => _busy.add(rule.id));
    try {
      final ok =
          await context.read<CommunitiesController>().removeFilterRule(rule.id);
      if (!mounted) return;
      if (!ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.couldNotBlockCommunity)),
        );
      }
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyLocalized(l, error))),
      );
    } finally {
      if (mounted) setState(() => _busy.remove(rule.id));
    }
  }

  void _openCommunity(FilterRule rule) {
    final id = rule.communityId;
    if (id == null) return;
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => CommunityScreen(
          communityId: id,
          communityName: rule.communityName,
        ),
      ),
    );
  }

  Future<void> _addFilter() async {
    final l = AppLocalizations.of(context);
    final session = context.read<SessionController>();
    final communities = context.read<CommunitiesController>();
    final repo = context.read<LemmyRepository>();

    FilterRuleType type = FilterRuleType.community;
    FilterRuleTarget target = FilterRuleTarget.both;
    final patternController = TextEditingController();
    final searchController = TextEditingController();
    List<CommunityView> communityResults = const <CommunityView>[];
    List<PersonView> personResults = const <PersonView>[];
    CommunityView? pickedCommunity;
    PersonView? pickedPerson;
    bool searching = false;
    String? validationError;
    Timer? debounce;

    Future<void> runSearch(StateSetter setDialogState, String query) async {
      final q = query.trim();
      if (q.length < 2) {
        setDialogState(() {
          communityResults = const <CommunityView>[];
          personResults = const <PersonView>[];
          searching = false;
        });
        return;
      }
      setDialogState(() => searching = true);
      try {
        final results = await repo.search(
          query: q,
          type: type == FilterRuleType.community
              ? SearchType.communities
              : SearchType.users,
        );
        if (!mounted) return;
        setDialogState(() {
          communityResults = results.communities;
          personResults = results.users;
          searching = false;
        });
      } on Object {
        if (mounted) setDialogState(() => searching = false);
      }
    }

    final messenger = ScaffoldMessenger.of(context);
    final created = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final String searchHintText = (type == FilterRuleType.community
              ? l.searchCommunityHint
              : l.searchPersonHint) as String;
          final String patternLabelText = (type == FilterRuleType.keyword
              ? l.filterTypeKeyword
              : l.filterTypeRegex);
          final String patternHintText = (type == FilterRuleType.keyword
              ? l.filterKeywordHint
              : l.filterRegexHint);

          void validate() {
            if (type == FilterRuleType.regex) {
              final err = validateRegexPattern(patternController.text);
              validationError = switch (err) {
                'empty' => l.filterPatternEmpty,
                'tooLong' => l.filterPatternTooLong,
                'invalid' => l.filterRegexInvalid,
                _ => null,
              };
            } else if (type == FilterRuleType.keyword) {
              validationError = patternController.text.trim().isEmpty
                  ? l.filterPatternEmpty
                  : null;
            } else {
              validationError = null;
            }
          }

          return AlertDialog(
            title: Text(l.addFilter),
            content: SingleChildScrollView(
              child: SizedBox(
                width: double.maxFinite,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SegmentedButton<FilterRuleType>(
                      segments: [
                        ButtonSegment(
                          value: FilterRuleType.community,
                          label: Text(l.filterTypeCommunity),
                        ),
                        ButtonSegment(
                          value: FilterRuleType.person,
                          label: Text(l.filterTypePerson),
                        ),
                        ButtonSegment(
                          value: FilterRuleType.keyword,
                          label: Text(l.filterTypeKeyword),
                        ),
                        ButtonSegment(
                          value: FilterRuleType.regex,
                          label: Text(l.filterTypeRegex),
                        ),
                      ],
                      selected: {type},
                      onSelectionChanged: (selection) {
                        setDialogState(() {
                          type = selection.first;
                          validationError = null;
                          communityResults = const <CommunityView>[];
                          personResults = const <PersonView>[];
                          searchController.clear();
                        });
                      },
                    ),
                    const SizedBox(height: 14),
                    if (type == FilterRuleType.community ||
                        type == FilterRuleType.person) ...[
                      TextField(
                        controller: searchController,
                        decoration: InputDecoration(
                          hintText: searchHintText,
                          prefixIcon:
                              const Icon(Icons.search_rounded, size: 19),
                        ),
                        onChanged: (value) {
                          debounce?.cancel();
                          debounce = Timer(
                            const Duration(milliseconds: 350),
                            () => runSearch(setDialogState, value),
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      if (searching)
                        const Center(
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      else if (type == FilterRuleType.community)
                        for (final view in communityResults)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: CommunityAvatar(
                              name: view.community.name,
                              imageUrl: view.community.icon,
                              size: 36,
                            ),
                            title: Text('c/${view.community.name}'),
                            onTap: () {
                              pickedCommunity = view;
                              Navigator.pop(context, true);
                            },
                          )
                      else
                        for (final view in personResults)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: UserAvatar(
                              name: view.person.name,
                              imageUrl: view.person.avatar,
                              size: 36,
                            ),
                            title: Text('u/${view.person.name}'),
                            onTap: () {
                              pickedPerson = view;
                              Navigator.pop(context, true);
                            },
                          ),
                    ] else ...[
                      TextField(
                        controller: patternController,
                        decoration: InputDecoration(
                          labelText: patternLabelText,
                          hintText: patternHintText,
                          errorText: validationError,
                        ),
                        onChanged: (_) => setDialogState(validate),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        l.filterAppliesTo,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 8),
                      SegmentedButton<FilterRuleTarget>(
                        segments: [
                          ButtonSegment(
                            value: FilterRuleTarget.posts,
                            label: Text(l.filterTargetPosts),
                          ),
                          ButtonSegment(
                            value: FilterRuleTarget.comments,
                            label: Text(l.filterTargetComments),
                          ),
                          ButtonSegment(
                            value: FilterRuleTarget.both,
                            label: Text(l.filterTargetBoth),
                          ),
                        ],
                        selected: {target},
                        onSelectionChanged: (selection) =>
                            setDialogState(() => target = selection.first),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(l.cancel),
              ),
              FilledButton(
                onPressed: () {
                  if (type == FilterRuleType.keyword ||
                      type == FilterRuleType.regex) {
                    validate();
                    if (validationError != null) {
                      setDialogState(() {});
                      return;
                    }
                  }
                  Navigator.pop(context, true);
                },
                child: Text(l.create),
              ),
            ],
          );
        },
      ),
    );
    debounce?.cancel();

    FilterRule? rule;
    switch (type) {
      case FilterRuleType.community:
        if (pickedCommunity != null) {
          final view = pickedCommunity!;
          rule = FilterRule(
            id: 'community-${view.community.id}',
            type: FilterRuleType.community,
            communityId: view.community.id,
            communityName: view.community.name,
            communityTitle: view.community.title,
            communityIcon: view.community.icon,
          );
        }
      case FilterRuleType.person:
        if (pickedPerson != null) {
          final view = pickedPerson!;
          rule = FilterRule(
            id: 'person-${view.person.id}',
            type: FilterRuleType.person,
            personId: view.person.id,
            personName: view.person.name,
            personAvatar: view.person.avatar,
          );
        }
      case FilterRuleType.keyword:
      case FilterRuleType.regex:
        final pattern = patternController.text.trim();
        if (pattern.isNotEmpty) {
          rule = FilterRule(
            id: FilterRule.newRuleId(),
            type: type,
            pattern: pattern,
            target: target,
          );
        }
    }
    patternController.dispose();
    searchController.dispose();
    if (created != true || rule == null || !mounted) return;
    if (!session.isAuthenticated && rule.type == FilterRuleType.person) {
      // Local person rules work anonymously too (hide locally).
    }
    try {
      final ok = await communities.addFilterRule(rule);
      if (!mounted) return;
      if (!ok) {
        messenger.showSnackBar(
          SnackBar(content: Text(l.couldNotBlockCommunity)),
        );
        return;
      }
      _pruneFeeds();
      messenger.showSnackBar(
        SnackBar(content: Text(l.filterAdded)),
      );
    } on Object catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(friendlyLocalized(l, error))),
      );
    }
  }

  List<FilterRule> _rulesForTab(CommunitiesController communities) {
    return switch (_tab) {
      _FiltersTab.communities =>
        communities.rulesOfType(FilterRuleType.community),
      _FiltersTab.people => communities.rulesOfType(FilterRuleType.person),
      _FiltersTab.posts => communities.filterRules
          .where(
            (r) =>
                (r.type == FilterRuleType.keyword ||
                    r.type == FilterRuleType.regex) &&
                r.appliesToPosts,
          )
          .toList(),
      _FiltersTab.comments => communities.filterRules
          .where(
            (r) =>
                (r.type == FilterRuleType.keyword ||
                    r.type == FilterRuleType.regex) &&
                r.appliesToComments,
          )
          .toList(),
    };
  }

  String _emptyMessage(AppLocalizations l) => switch (_tab) {
        _FiltersTab.communities => l.filtersEmptyCommunities,
        _FiltersTab.people => l.filtersEmptyPeople,
        _FiltersTab.posts => l.filtersEmptyPosts,
        _FiltersTab.comments => l.filtersEmptyComments,
      };

  IconData _tabIcon(_FiltersTab tab) => switch (tab) {
        _FiltersTab.communities => Icons.block_rounded,
        _FiltersTab.people => Icons.person_off_outlined,
        _FiltersTab.posts => Icons.dynamic_feed_outlined,
        _FiltersTab.comments => Icons.mode_comment_outlined,
      };

  String _tabLabel(AppLocalizations l, _FiltersTab tab) => switch (tab) {
        _FiltersTab.communities => l.filterTypeCommunity,
        _FiltersTab.people => l.filterTypePerson,
        _FiltersTab.posts => l.filterTargetPosts,
        _FiltersTab.comments => l.filterTargetComments,
      };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final session = context.watch<SessionController>();
    final communities = context.watch<CommunitiesController>();
    final items = _rulesForTab(communities);

    return Scaffold(
      appBar: DetailAppBar(title: l.filters, session: session),
      floatingActionButton: FloatingActionButton(
        onPressed: _addFilter,
        child: const Icon(Icons.add_rounded),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: SegmentedButton<_FiltersTab>(
                segments: [
                  for (final tab in _FiltersTab.values)
                    ButtonSegment(
                      value: tab,
                      icon: Icon(_tabIcon(tab), size: 17),
                      label: Text(_tabLabel(l, tab)),
                    ),
                ],
                selected: {_tab},
                onSelectionChanged: (selection) =>
                    setState(() => _tab = selection.first),
                showSelectedIcon: false,
              ),
            ),
            Expanded(
              child: items.isEmpty
                  ? EmptyView(
                      message: _emptyMessage(l),
                      icon: _tabIcon(_tab),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 96),
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final rule = items[index];
                        final both = rule.appliesToPosts &&
                            rule.appliesToComments &&
                            (rule.type == FilterRuleType.keyword ||
                                rule.type == FilterRuleType.regex);
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: switch (rule.type) {
                            FilterRuleType.community => CommunityAvatar(
                                name: rule.communityName,
                                imageUrl: rule.communityIcon,
                                size: 38,
                              ),
                            FilterRuleType.person => UserAvatar(
                                name: rule.personName,
                                imageUrl: rule.personAvatar,
                                size: 38,
                              ),
                            _ => Icon(
                                rule.type == FilterRuleType.regex
                                    ? Icons.terminal_rounded
                                    : Icons.text_fields_rounded,
                                color: context.colors.textMuted,
                              ),
                          },
                          title: Text(
                            rule.displayTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            [
                              if (rule.displaySubtitle != null)
                                rule.displaySubtitle!,
                              if (both) l.filterTargetBoth,
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: IconButton(
                            tooltip: l.deleteAction,
                            onPressed: _busy.contains(rule.id)
                                ? null
                                : () => _remove(rule),
                            icon: _busy.contains(rule.id)
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.delete_outline_rounded),
                          ),
                          onTap: rule.type == FilterRuleType.community
                              ? () => _openCommunity(rule)
                              : null,
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
