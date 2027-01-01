import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:html/dom.dart' as html;
import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xml/xml.dart';

import 'features/calendar/calendar_screen.dart';
import 'features/feedback/feedback_screen.dart';
import 'features/more/more_screen.dart';
import 'features/music/music_screen.dart';
import 'features/notifications/push_service.dart';
import 'features/panevritmia/panevritmia_screen.dart';
import 'features/settings/settings_screen.dart';
import 'core/app_strings.dart';
import 'core/site_api.dart';

const _ink = Color(0xFF20344A);
const _blue = Color(0xFF3D6594);
const _cyan = Color(0xFF25A9D6);
const _gold = Color(0xFFC3A46B);
const _goldSoft = Color(0xFFF5F0E4);
const _paper = Color(0xFFF7F8F6);
const _muted = Color(0xFF718092);
const _feedUrl = 'https://duhovnasvetlina.com/novini-hidden.feed?type=rss';
const _siteUrl = 'https://duhovnasvetlina.com';
const _newsPageUrl = 'https://duhovnasvetlina.com/novini.html';
const _savedThoughtsKey = 'saved_daily_thoughts_v1';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferences.getInstance();
  final pushService = PushService(preferences: preferences);
  await pushService.initialize();
  runApp(
    DuhovnaSvetlinaApp(preferences: preferences, pushService: pushService),
  );
}

class DuhovnaSvetlinaApp extends StatelessWidget {
  const DuhovnaSvetlinaApp({
    required this.preferences,
    required this.pushService,
    super.key,
  });

  final SharedPreferences preferences;
  final PushService pushService;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Духовна светлина'.tr,
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: _paper,
      colorScheme: ColorScheme.fromSeed(
        seedColor: _blue,
        primary: _blue,
        secondary: _cyan,
        tertiary: _gold,
        surface: _paper,
      ),
    ),
    home: MainNavigation(preferences: preferences, pushService: pushService),
  );
}

class MainNavigation extends StatefulWidget {
  const MainNavigation({
    required this.preferences,
    required this.pushService,
    super.key,
  });

  final SharedPreferences preferences;
  final PushService pushService;

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _selectedIndex = 0;
  late List<SavedThought> _savedThoughts;

  @override
  void initState() {
    super.initState();
    _savedThoughts = _readSavedThoughts();
  }

  void _openPrayer() => setState(() => _selectedIndex = 1);

  void _pushPage(Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  List<SavedThought> _readSavedThoughts() {
    final stored = widget.preferences.getString(_savedThoughtsKey);
    if (stored == null || stored.isEmpty) return [];

    try {
      final decoded = jsonDecode(stored);
      if (decoded is! List) return [];
      final thoughts = decoded
          .whereType<Map>()
          .map((item) {
            try {
              return SavedThought.fromJson(Map<String, dynamic>.from(item));
            } catch (_) {
              return null;
            }
          })
          .whereType<SavedThought>()
          .where((thought) => thought.quote.trim().isNotEmpty)
          .toList();
      thoughts.sort((a, b) => a.savedAt.compareTo(b.savedAt));
      return thoughts;
    } catch (_) {
      return [];
    }
  }

  void _toggleSavedThought(String quote, String author) {
    final existingIndex = _savedThoughts.indexWhere(
      (thought) => thought.quote == quote && thought.author == author,
    );
    final updated = [..._savedThoughts];
    if (existingIndex >= 0) {
      updated.removeAt(existingIndex);
    } else {
      updated.add(
        SavedThought(quote: quote, author: author, savedAt: DateTime.now()),
      );
    }
    updated.sort((a, b) => a.savedAt.compareTo(b.savedAt));

    setState(() => _savedThoughts = updated);
    unawaited(_persistSavedThoughts(updated));
  }

  void _removeSavedThought(SavedThought thought) {
    final updated = _savedThoughts
        .where(
          (saved) =>
              saved.quote != thought.quote ||
              saved.author != thought.author ||
              saved.savedAt != thought.savedAt,
        )
        .toList();
    setState(() => _savedThoughts = updated);
    unawaited(_persistSavedThoughts(updated));
  }

  Future<void> _persistSavedThoughts(List<SavedThought> thoughts) async {
    await widget.preferences.setString(
      _savedThoughtsKey,
      jsonEncode(thoughts.map((thought) => thought.toJson()).toList()),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: IndexedStack(
      index: _selectedIndex,
      children: [
        HomeScreen(
          savedThoughts: _savedThoughts,
          onToggleSaved: _toggleSavedThought,
          onOpenPrayer: _openPrayer,
        ),
        const PrayerScreen(),
        const CalendarScreen(),
        const MusicScreen(),
        MoreScreen(
          onOpenNews: () => _pushPage(const NewsScreen()),
          onOpenPanevritmia: () => _pushPage(const PanevritmiaScreen()),
          onOpenSettings: () =>
              _pushPage(SettingsScreen(pushService: widget.pushService)),
          onOpenFeedback: () => _pushPage(const FeedbackScreen()),
          onOpenSaved: (context) => SavedThoughtsScreen(
            thoughts: _savedThoughts,
            onRemove: _removeSavedThought,
            onOpenToday: () {
              Navigator.of(context).pop();
              setState(() => _selectedIndex = 0);
            },
          ),
        ),
      ],
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: _selectedIndex,
      onDestinationSelected: (index) => setState(() => _selectedIndex = index),
      backgroundColor: Colors.white,
      indicatorColor: _gold.withValues(alpha: 0.17),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysHide,
      height: 66,
      destinations: [
        NavigationDestination(
          icon: Icon(Icons.wb_sunny_outlined),
          selectedIcon: Icon(Icons.wb_sunny_rounded),
          label: 'Днес'.tr,
          tooltip: 'Днес'.tr,
        ),
        NavigationDestination(
          icon: Icon(Icons.volunteer_activism_outlined),
          selectedIcon: Icon(Icons.volunteer_activism_rounded),
          label: 'Молитва'.tr,
          tooltip: 'Молитва'.tr,
        ),
        NavigationDestination(
          icon: Icon(Icons.calendar_month_outlined),
          selectedIcon: Icon(Icons.calendar_month_rounded),
          label: 'Календар'.tr,
          tooltip: 'Календар'.tr,
        ),
        NavigationDestination(
          icon: Icon(Icons.music_note_outlined),
          selectedIcon: Icon(Icons.music_note_rounded),
          label: 'Музика'.tr,
          tooltip: 'Музика'.tr,
        ),
        NavigationDestination(
          icon: Icon(Icons.more_horiz_rounded),
          selectedIcon: Icon(Icons.grid_view_rounded),
          label: 'Още'.tr,
          tooltip: 'Още'.tr,
        ),
      ],
    ),
  );
}

class SavedThought {
  const SavedThought({
    required this.quote,
    required this.author,
    required this.savedAt,
  });

  final String quote;
  final String author;
  final DateTime savedAt;

  factory SavedThought.fromJson(Map<String, dynamic> json) => SavedThought(
    quote: json['quote'] as String? ?? '',
    author: json['author'] as String? ?? '',
    savedAt:
        DateTime.tryParse(json['savedAt'] as String? ?? '') ?? DateTime.now(),
  );

  Map<String, Object> toJson() => {
    'quote': quote,
    'author': author,
    'savedAt': savedAt.toIso8601String(),
  };
}

class DailyInfo {
  const DailyInfo({
    required this.date,
    required this.moonPhase,
    required this.moonImageUrl,
    required this.sunrise,
    required this.sunset,
    this.illuminationPercent,
  });

  final DateTime? date;
  final String moonPhase;
  final Uri? moonImageUrl;
  final String sunrise;
  final String sunset;
  final int? illuminationPercent;
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    required this.savedThoughts,
    required this.onToggleSaved,
    required this.onOpenPrayer,
    super.key,
  });

  final List<SavedThought> savedThoughts;
  final void Function(String quote, String author) onToggleSaved;
  final VoidCallback onOpenPrayer;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _thought = '« Никой не ме обича – казва някой. Ти кого обичаш? »';
  String _thoughtAuthor = '~ Учителя ~';
  DailyInfo? _dailyInfo;
  bool _dailyInfoLoading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_loadHomeData());
  }

  Future<void> _loadHomeData() async {
    try {
      final response = await SiteApi().getData('home');
      final payload = response['data'];
      if (payload is Map<String, dynamic>) {
        final thought = payload['thought'];
        final information = payload['information'];
        if (!mounted) return;
        setState(() {
          _dailyInfoLoading = false;
          if (thought is Map<String, dynamic>) {
            final quote = (thought['quote'] as String? ?? '').trim();
            final attribution = (thought['attribution'] as String? ?? '')
                .trim();
            if (quote.isNotEmpty) _thought = quote;
            if (attribution.isNotEmpty) _thoughtAuthor = attribution;
          }
          if (information is Map<String, dynamic>) {
            _dailyInfo = DailyInfo(
              date: DateTime.tryParse(information['date'] as String? ?? ''),
              moonPhase: information['moon_phase'] as String? ?? '',
              moonImageUrl: null,
              sunrise: information['sunrise'] as String? ?? '',
              sunset: information['sunset'] as String? ?? '',
              illuminationPercent:
                  (information['moon_illumination_percent'] as num?)?.round(),
            );
          }
        });
        return;
      }
    } catch (_) {
      // The old Joomla site remains a fallback until the Laravel API is live.
    }

    try {
      final response = await http
          .get(Uri.parse(_siteUrl))
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) return;

      final document = html_parser.parse(response.body);
      final content = document.querySelector(
        '.thought_of_the_day .sppb-addon-content',
      );

      String readNode(html.Node node) {
        if (node is html.Text) return node.data;
        if (node is html.Element) {
          if (node.localName == 'br') return '\n';
          return node.nodes.map(readNode).join();
        }
        return '';
      }

      final lines = content == null
          ? <String>[]
          : content.nodes
                .map(readNode)
                .join()
                .split('\n')
                .map((line) => line.replaceAll('\u00a0', ' ').trim())
                .where((line) => line.isNotEmpty)
                .toList();
      final dailyInfo = _readDailyInfo(document);
      if (!mounted) return;

      setState(() {
        if (lines.isNotEmpty) {
          _thought = lines.first;
          if (lines.length > 1) _thoughtAuthor = lines.skip(1).join(' ');
        }
        _dailyInfo = dailyInfo;
      });
    } catch (_) {
      // Keep the last known thought available when the site cannot be reached.
    } finally {
      if (mounted) setState(() => _dailyInfoLoading = false);
    }
  }

  DailyInfo? _readDailyInfo(html.Document document) {
    html.Element? content;
    for (final heading in document.querySelectorAll('.sppb-addon-title')) {
      if (_cleanText(heading.text).toLowerCase() == 'информация за деня') {
        final parent = heading.parent;
        if (parent is html.Element) {
          content = parent.querySelector('.custom') ?? parent;
        }
        break;
      }
    }
    if (content == null) return null;

    final dateText = content
        .querySelector('.calendar-content span')
        ?.text
        .trim();
    final moonPhase = content.querySelector('.moon-content span')?.text.trim();
    final moonImage = content
        .querySelector('.moon-content img')
        ?.attributes['src'];
    final sunTimes = content.querySelectorAll('.sun-footer.sun-content span');
    final sunrise = sunTimes.isNotEmpty ? sunTimes[0].text.trim() : '';
    final sunset = sunTimes.length > 1 ? sunTimes[1].text.trim() : '';
    if ((moonPhase ?? '').isEmpty && sunrise.isEmpty && sunset.isEmpty) {
      return null;
    }

    return DailyInfo(
      date: _parseSiteDate(dateText ?? ''),
      moonPhase: moonPhase ?? '',
      moonImageUrl: moonImage == null ? null : _resolveSiteUri(moonImage),
      sunrise: sunrise,
      sunset: sunset,
    );
  }

  void _refreshHomeData() {
    setState(() => _dailyInfoLoading = true);
    unawaited(_loadHomeData());
  }

  @override
  Widget build(BuildContext context) {
    final isSaved = widget.savedThoughts.any(
      (thought) =>
          thought.quote == _thought && thought.author == _thoughtAuthor,
    );

    return SafeArea(
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 0),
              child: Row(
                children: [
                  Image.asset(
                    'assets/images/duhovna_svetlina_logo2.png',
                    width: 184,
                    height: 48,
                    fit: BoxFit.contain,
                    alignment: Alignment.centerLeft,
                  ),
                  const Spacer(),
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: _goldSoft,
                      shape: BoxShape.circle,
                      border: Border.all(color: _gold.withValues(alpha: 0.28)),
                    ),
                    child: const Icon(
                      Icons.spa_rounded,
                      color: _blue,
                      size: 21,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
              child: _DailyInfoCard(
                info: _dailyInfo,
                isLoading: _dailyInfoLoading,
                onRefresh: _refreshHomeData,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _ThoughtCard(
                quote: _thought,
                author: _thoughtAuthor.tr,
                isSaved: isSaved,
                onSave: () => widget.onToggleSaved(_thought, _thoughtAuthor),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 25, 22, 12),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: const BoxDecoration(
                      color: _goldSoft,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.favorite_rounded,
                      color: _gold,
                      size: 17,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      'Бъди част от доброто'.tr,
                      style: TextStyle(
                        color: _ink,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: widget.onOpenPrayer,
                    icon: const Icon(Icons.menu_book_rounded, size: 15),
                    label: Text(
                      'Виж всички'.tr,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: _blue,
                      backgroundColor: _goldSoft,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 26),
              child: _PrayerFeatureCard(onTap: widget.onOpenPrayer),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(24, 0, 24, 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.auto_awesome_rounded, size: 14, color: _gold),
                  SizedBox(width: 7),
                  Text(
                    'Светлина, мир и любов'.tr,
                    style: TextStyle(color: _muted, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DailyInfoCard extends StatelessWidget {
  const _DailyInfoCard({
    required this.info,
    required this.isLoading,
    required this.onRefresh,
  });

  final DailyInfo? info;
  final bool isLoading;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: _gold.withValues(alpha: 0.24)),
      boxShadow: [
        BoxShadow(
          color: _ink.withValues(alpha: 0.05),
          blurRadius: 18,
          offset: const Offset(0, 7),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: const BoxDecoration(
                color: _goldSoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.wb_twilight_rounded,
                color: _gold,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Информация за деня'.tr,
                    style: TextStyle(
                      color: _ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    AppStrings.date(info?.date ?? DateTime.now()),
                    style: const TextStyle(
                      color: _muted,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onRefresh,
              tooltip: 'Обнови информацията'.tr,
              visualDensity: VisualDensity.compact,
              style: IconButton.styleFrom(
                foregroundColor: _blue,
                backgroundColor: _paper,
                minimumSize: const Size(36, 36),
              ),
              icon: const Icon(Icons.refresh_rounded, size: 18),
            ),
          ],
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 11),
          child: Divider(height: 1, color: Color(0xFFEDE7DA)),
        ),
        Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: const BoxDecoration(
                color: _paper,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: info?.moonImageUrl == null
                  ? const Icon(
                      Icons.nights_stay_rounded,
                      color: _blue,
                      size: 21,
                    )
                  : Image.network(
                      info!.moonImageUrl.toString(),
                      width: 30,
                      height: 30,
                      errorBuilder: (context, error, stackTrace) => const Icon(
                        Icons.nights_stay_rounded,
                        color: _blue,
                        size: 21,
                      ),
                    ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Фаза на Луната'.tr,
                    style: TextStyle(color: _muted, fontSize: 10),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    info?.moonPhase.isNotEmpty == true
                        ? info!.moonPhase.tr
                        : isLoading
                        ? 'Зареждаме данните…'.tr
                        : 'Няма налични данни'.tr,
                    style: const TextStyle(
                      color: _ink,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (info?.illuminationPercent != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      '${'Осветеност'.tr} ${info!.illuminationPercent}%',
                      style: const TextStyle(color: _muted, fontSize: 10),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 11),
        Row(
          children: [
            Expanded(
              child: _DailyTimeTile(
                label: 'Изгрев'.tr,
                value: info?.sunrise ?? '',
                icon: Icons.wb_sunny_outlined,
                color: _gold,
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: _DailyTimeTile(
                label: 'Залез'.tr,
                value: info?.sunset ?? '',
                icon: Icons.wb_twilight_rounded,
                color: _cyan,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _DailyTimeTile extends StatelessWidget {
  const _DailyTimeTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(
      color: _paper,
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: const Color(0xFFECEFF1)),
    ),
    child: Row(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 7),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: _muted, fontSize: 9)),
              const SizedBox(height: 1),
              Text(
                value.isEmpty ? '—' : value,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _ThoughtCard extends StatelessWidget {
  const _ThoughtCard({
    required this.quote,
    required this.author,
    required this.isSaved,
    required this.onSave,
  });

  final String quote;
  final String author;
  final bool isSaved;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) => Container(
    height: quote.length <= 110 ? 300 : (quote.length <= 180 ? 350 : 370),
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(26),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF20344A).withValues(alpha: 0.16),
          blurRadius: 22,
          offset: const Offset(0, 12),
        ),
      ],
    ),
    child: Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/images/prayer-woman.jpg',
          fit: BoxFit.cover,
          alignment: const Alignment(0, 0.40),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x1020344A), Color(0x3030475C), Color(0xE8172B40)],
              stops: [0, 0.37, 1],
            ),
          ),
        ),
        Positioned(
          top: 17,
          left: 17,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.94),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.auto_awesome, color: _cyan, size: 15),
                SizedBox(width: 6),
                Text(
                  'МИСЪЛ ЗА ДЕНЯ'.tr,
                  style: TextStyle(
                    color: _blue,
                    fontSize: 10,
                    letterSpacing: 0.8,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          top: 13,
          right: 13,
          child: IconButton(
            onPressed: onSave,
            tooltip: isSaved ? 'Премахни от запазени'.tr : 'Запази мисълта'.tr,
            style: IconButton.styleFrom(
              backgroundColor: isSaved
                  ? _gold
                  : Colors.white.withValues(alpha: 0.91),
              foregroundColor: isSaved ? Colors.white : _gold,
            ),
            icon: Icon(
              isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
            ),
          ),
        ),
        Positioned(
          left: 23,
          right: 23,
          top: 104,
          bottom: 23,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                quote,
                maxLines: 5,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white,
                  fontFamily: 'serif',
                  fontSize: quote.length > 180 ? 17 : 20,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                  shadows: [Shadow(color: Color(0x66000000), blurRadius: 8)],
                ),
              ),
              SizedBox(height: 13),
              Row(
                children: [
                  SizedBox(
                    width: 24,
                    child: Divider(color: Color(0xFFE1C47E), thickness: 2),
                  ),
                  SizedBox(width: 8),
                  Text(
                    author,
                    style: TextStyle(
                      color: Color(0xFFE2F6FC),
                      fontSize: 12,
                      letterSpacing: 0.4,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class SavedThoughtsScreen extends StatelessWidget {
  const SavedThoughtsScreen({
    required this.thoughts,
    required this.onRemove,
    required this.onOpenToday,
    super.key,
  });

  final List<SavedThought> thoughts;
  final ValueChanged<SavedThought> onRemove;
  final VoidCallback onOpenToday;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _paper,
    body: SafeArea(
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(23, 24, 23, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: const BoxDecoration(
                      color: _goldSoft,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.bookmarks_rounded, color: _gold),
                  ),
                  const SizedBox(height: 17),
                  Text(
                    'ЛИЧНА КОЛЕКЦИЯ'.tr,
                    style: TextStyle(
                      color: _gold,
                      letterSpacing: 1.1,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Запазени мисли'.tr,
                    style: TextStyle(
                      color: _ink,
                      fontSize: 27,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.35,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Думи, към които можеш да се връщаш.'.tr,
                    style: TextStyle(color: _muted, fontSize: 14),
                  ),
                  if (thoughts.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFE7EDF1)),
                      ),
                      child: Text(
                        '${thoughts.length} ${AppStrings.savedThoughtCount(thoughts.length)} · ${'от най-старата'.tr}',
                        style: const TextStyle(
                          color: _blue,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (thoughts.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 24),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(23, 28, 23, 24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: const Color(0xFFE7EDF1)),
                    boxShadow: [
                      BoxShadow(
                        color: _ink.withValues(alpha: 0.045),
                        blurRadius: 22,
                        offset: const Offset(0, 9),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 70,
                        height: 70,
                        decoration: const BoxDecoration(
                          color: _goldSoft,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.bookmark_add_rounded,
                          color: _gold,
                          size: 31,
                        ),
                      ),
                      const SizedBox(height: 17),
                      Text(
                        'Още няма запазени мисли'.tr,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _ink,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        'Когато откриеш думи, които искаш да запазиш, докосни отметката върху мисълта за деня.'
                            .tr,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _muted,
                          height: 1.45,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 19),
                      FilledButton.icon(
                        onPressed: onOpenToday,
                        icon: const Icon(Icons.wb_sunny_rounded, size: 18),
                        label: Text('Към мисълта за деня'.tr),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          backgroundColor: _blue,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  final thought = thoughts[index];
                  return _SavedThoughtCard(
                    thought: thought,
                    onRemove: () => onRemove(thought),
                  );
                }, childCount: thoughts.length),
              ),
            ),
        ],
      ),
    ),
  );
}

class _SavedThoughtCard extends StatelessWidget {
  const _SavedThoughtCard({required this.thought, required this.onRemove});

  final SavedThought thought;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.fromLTRB(17, 13, 15, 17),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(21),
      border: Border.all(color: const Color(0xFFE7EDF1)),
      boxShadow: [
        BoxShadow(
          color: _ink.withValues(alpha: 0.035),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.event_available_rounded, color: _gold, size: 16),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                _bulgarianDateTime(thought.savedAt),
                style: const TextStyle(
                  color: _muted,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            IconButton(
              onPressed: onRemove,
              tooltip: 'Премахни от запазени'.tr,
              visualDensity: VisualDensity.compact,
              style: IconButton.styleFrom(
                foregroundColor: _gold,
                backgroundColor: _goldSoft,
                minimumSize: const Size(36, 36),
              ),
              icon: const Icon(Icons.bookmark_rounded, size: 19),
            ),
          ],
        ),
        const SizedBox(height: 7),
        Text(
          thought.quote,
          style: const TextStyle(
            color: _ink,
            fontFamily: 'serif',
            fontSize: 18,
            height: 1.42,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (thought.author.isNotEmpty) ...[
          const SizedBox(height: 13),
          Row(
            children: [
              Container(
                width: 22,
                height: 2,
                decoration: BoxDecoration(
                  color: _gold,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  thought.author.tr,
                  style: const TextStyle(
                    color: _blue,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    ),
  );
}

class _PrayerFeatureCard extends StatelessWidget {
  const _PrayerFeatureCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(22),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xFFE7EDF1)),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.asset(
                'assets/images/prayer-yoga.jpg',
                width: 88,
                height: 88,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Молитвена верига'.tr,
                    style: TextStyle(
                      color: _ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Нека заедно изпратим добра мисъл и молитва.'.tr,
                    style: TextStyle(color: _muted, height: 1.35, fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(
                color: _goldSoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.volunteer_activism_rounded,
                color: _gold,
                size: 17,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class PrayerScreen extends StatefulWidget {
  const PrayerScreen({super.key});

  @override
  State<PrayerScreen> createState() => _PrayerScreenState();
}

class _PrayerScreenState extends State<PrayerScreen> {
  late Future<List<SiteArticle>> _posts;

  @override
  void initState() {
    super.initState();
    _posts = _loadPosts();
  }

  Future<List<SiteArticle>> _loadPosts() async {
    try {
      final response = await SiteApi().getData(
        'articles',
        query: {'section': 'prayer'},
      );
      final raw = response['data'];
      if (raw is List) {
        final posts = raw
            .whereType<Map>()
            .map(_siteArticleFromApi)
            .whereType<SiteArticle>()
            .toList();
        if (posts.isNotEmpty) return posts;
      }
    } catch (_) {
      // Keep RSS support while the site is still hosted on Joomla.
    }

    final response = await http
        .get(
          Uri.parse(_feedUrl),
          headers: const {'Accept': 'application/rss+xml, application/xml'},
        )
        .timeout(const Duration(seconds: 18));
    if (response.statusCode != 200) {
      throw Exception('Сайтът върна код \${response.statusCode}.');
    }

    final document = XmlDocument.parse(response.body);
    return document
        .findAllElements('item')
        .map((item) {
          final rawDescription =
              item.getElement('description')?.innerText ?? '';
          return SiteArticle(
            title: _cleanText(item.getElement('title')?.innerText ?? ''),
            summary: _cleanText(rawDescription),
            link: item.getElement('link')?.innerText.trim() ?? _siteUrl,
            date: _parseFeedDate(item.getElement('pubDate')?.innerText ?? ''),
            imageUrl: _firstImageUrl(rawDescription),
          );
        })
        .where((post) => post.title.isNotEmpty)
        .toList();
  }

  Future<void> _refresh() async {
    final next = _loadPosts();
    setState(() => _posts = next);
    try {
      await next;
    } catch (_) {
      // FutureBuilder displays the network error with a retry action.
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 14, 22, 6),
            child: Row(
              children: [
                Image.asset(
                  'assets/images/duhovna_svetlina_logo2.png',
                  width: 164,
                  height: 43,
                  fit: BoxFit.contain,
                  alignment: Alignment.centerLeft,
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Обнови',
                  onPressed: _refresh,
                  style: IconButton.styleFrom(
                    backgroundColor: _goldSoft,
                    foregroundColor: _blue,
                  ),
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(23, 12, 23, 20),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: _goldSoft,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Color(0xFFE1D6BF)),
                  ),
                  child: const Icon(
                    Icons.volunteer_activism_rounded,
                    color: _gold,
                    size: 23,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Молитвена верига'.tr,
                        style: TextStyle(
                          color: _ink,
                          fontSize: 25,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.4,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Споделени молитви и добри мисли от общността.'.tr,
                        style: TextStyle(
                          color: _muted,
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        FutureBuilder<List<SiteArticle>>(
          future: _posts,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(strokeWidth: 2.5),
                      SizedBox(height: 14),
                      Text(
                        'Зареждаме новите публикации…'.tr,
                        style: TextStyle(color: _muted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              );
            }
            if (snapshot.hasError) {
              return SliverFillRemaining(
                hasScrollBody: false,
                child: _FeedMessage(
                  icon: Icons.cloud_off_outlined,
                  title: 'Не успяхме да заредим публикациите'.tr,
                  body: 'Провери връзката си и опитай отново.'.tr,
                  actionLabel: 'Опитай пак'.tr,
                  onAction: _refresh,
                ),
              );
            }
            final posts = snapshot.data ?? const <SiteArticle>[];
            if (posts.isEmpty) {
              return SliverFillRemaining(
                hasScrollBody: false,
                child: _FeedMessage(
                  icon: Icons.markunread_mailbox_outlined,
                  title: 'Все още няма публикации'.tr,
                  body: 'Когато има новини, ще ги видиш тук.'.tr,
                  actionLabel: 'Обнови'.tr,
                  onAction: _refresh,
                ),
              );
            }
            return SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              sliver: SliverList.separated(
                itemCount: posts.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) => _PrayerPostCard(
                  post: posts[index],
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => SiteArticleScreen(post: posts[index]),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    ),
  );
}

class NewsScreen extends StatefulWidget {
  const NewsScreen({super.key});

  @override
  State<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends State<NewsScreen> {
  late Future<List<SiteArticle>> _posts;

  @override
  void initState() {
    super.initState();
    _posts = _loadNews();
  }

  Future<List<SiteArticle>> _loadNews() async {
    try {
      final response = await SiteApi().getData(
        'articles',
        query: {'section': 'news'},
      );
      final raw = response['data'];
      if (raw is List) {
        final posts = raw
            .whereType<Map>()
            .map(_siteArticleFromApi)
            .whereType<SiteArticle>()
            .toList();
        if (posts.isNotEmpty) return posts;
      }
    } catch (_) {
      // Keep the existing HTML parser until the Laravel API is deployed.
    }

    final prayerArticleLinksFuture = _loadPrayerArticleLinks();
    final response = await http
        .get(Uri.parse(_newsPageUrl), headers: const {'Accept': 'text/html'})
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw Exception('Сайтът върна код ${response.statusCode}.');
    }

    final prayerArticleLinks = await prayerArticleLinksFuture;

    final document = html_parser.parse(response.body);
    final container =
        document.querySelector('#minifrontpage-152') ??
        document.querySelector('.minifrontpage-default');
    if (container == null) {
      throw const FormatException('Не намерихме списъка с новини на сайта.');
    }

    final articles = <SiteArticle>[];
    final articleLinks = <String>{};
    for (final item in container.querySelectorAll('.mfp-table-cell-inner')) {
      final titleLink = item.querySelector('.mfp-introtitle a');
      final title = _cleanText(titleLink?.text ?? '');
      final rawLink = titleLink?.attributes['href'];
      if (title.isEmpty || rawLink == null || rawLink.trim().isEmpty) continue;

      final itemUri = _resolveSiteUri(rawLink, baseUrl: _newsPageUrl);
      if (itemUri == null) continue;
      final itemLinkKey = _articleUriKey(itemUri);
      if (prayerArticleLinks.contains(itemLinkKey)) continue;
      final imageSource =
          item.querySelector('img')?.attributes['src'] ??
          item.querySelector('img')?.attributes['data-src'];
      final imageUrl = imageSource == null
          ? null
          : _resolveSiteUri(imageSource, baseUrl: _newsPageUrl);
      final summaryHtml = item.querySelector('p')?.innerHtml ?? '';
      final dateText = item.querySelector('.mfp-date-author')?.text ?? '';
      if (!articleLinks.add(itemLinkKey)) continue;

      articles.add(
        SiteArticle(
          title: title,
          summary: _cleanText(summaryHtml),
          link: itemUri.toString(),
          date: _parseBulgarianNewsDate(dateText),
          imageUrl: imageUrl,
        ),
      );
    }
    for (final titleLink in container.querySelectorAll(
      '.mfp-other-article li a',
    )) {
      final title = _cleanText(titleLink.text);
      final rawLink = titleLink.attributes['href'];
      if (title.isEmpty || rawLink == null || rawLink.trim().isEmpty) continue;
      final itemUri = _resolveSiteUri(rawLink, baseUrl: _newsPageUrl);
      if (itemUri == null) continue;
      final itemLinkKey = _articleUriKey(itemUri);
      if (prayerArticleLinks.contains(itemLinkKey) ||
          !articleLinks.add(itemLinkKey))
        continue;
      articles.add(
        SiteArticle(
          title: title,
          summary: '',
          link: itemUri.toString(),
          date: null,
        ),
      );
    }
    if (articles.isEmpty) {
      throw const FormatException('На страницата няма намерени публикации.');
    }
    return articles;
  }

  Future<Set<String>> _loadPrayerArticleLinks() async {
    try {
      final response = await http
          .get(
            Uri.parse(_feedUrl),
            headers: const {'Accept': 'application/rss+xml, application/xml'},
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) return const {};

      final feed = XmlDocument.parse(response.body);
      return feed
          .findAllElements('item')
          .map((item) {
            final rawLink = item.getElement('link')?.innerText.trim() ?? '';
            final uri = _resolveSiteUri(rawLink);
            return uri == null ? '' : _articleUriKey(uri);
          })
          .where((link) => link.isNotEmpty)
          .toSet();
    } catch (_) {
      return const {};
    }
  }

  Future<void> _refresh() async {
    final next = _loadNews();
    setState(() => _posts = next);
    try {
      await next;
    } catch (_) {
      // FutureBuilder displays the network error with a retry action.
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _paper,
    body: SafeArea(
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 6),
              child: Row(
                children: [
                  Image.asset(
                    'assets/images/duhovna_svetlina_logo2.png',
                    width: 164,
                    height: 43,
                    fit: BoxFit.contain,
                    alignment: Alignment.centerLeft,
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Обнови новините'.tr,
                    onPressed: _refresh,
                    style: IconButton.styleFrom(
                      backgroundColor: _goldSoft,
                      foregroundColor: _blue,
                    ),
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(23, 12, 23, 20),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: _goldSoft,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE1D6BF)),
                    ),
                    child: const Icon(
                      Icons.article_rounded,
                      color: _gold,
                      size: 23,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Новини'.tr,
                          style: TextStyle(
                            color: _ink,
                            fontSize: 25,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Статии и вдъхновение от сайта.'.tr,
                          style: TextStyle(
                            color: _muted,
                            fontSize: 12,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          FutureBuilder<List<SiteArticle>>(
            future: _posts,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(strokeWidth: 2.5),
                        SizedBox(height: 14),
                        Text(
                          'Зареждаме новините…'.tr,
                          style: TextStyle(color: _muted, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                );
              }
              if (snapshot.hasError) {
                return SliverFillRemaining(
                  hasScrollBody: false,
                  child: _FeedMessage(
                    icon: Icons.cloud_off_outlined,
                    title: 'Не успяхме да заредим новините'.tr,
                    body: 'Провери връзката си и опитай отново.'.tr,
                    actionLabel: 'Опитай пак'.tr,
                    onAction: _refresh,
                  ),
                );
              }
              final posts = snapshot.data ?? const <SiteArticle>[];
              return SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                sliver: SliverList.separated(
                  itemCount: posts.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) => _NewsPostCard(
                    post: posts[index],
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => SiteArticleScreen(post: posts[index]),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    ),
  );
}

class _FeedMessage extends StatelessWidget {
  const _FeedMessage({
    required this.icon,
    required this.title,
    required this.body,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String body;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 42, color: _cyan),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _ink,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _muted, fontSize: 13),
          ),
          const SizedBox(height: 14),
          FilledButton.tonal(onPressed: onAction, child: Text(actionLabel)),
        ],
      ),
    ),
  );
}

class SiteArticle {
  const SiteArticle({
    required this.title,
    required this.summary,
    required this.link,
    required this.date,
    this.imageUrl,
    this.slug,
    this.contentHtml,
  });

  final String title;
  final String summary;
  final String link;
  final DateTime? date;
  final Uri? imageUrl;
  final String? slug;
  final String? contentHtml;
}

SiteArticle? _siteArticleFromApi(Map raw) {
  final value = Map<String, dynamic>.from(raw);
  final title = _cleanText(value['title'] as String? ?? '');
  final slug = (value['slug'] as String? ?? '').trim();
  if (title.isEmpty || slug.isEmpty) return null;

  final imageUrl = _resolveSiteUri(value['image_url'] as String? ?? '');
  final intro = value['intro_html'] as String? ?? '';
  final body = value['body'] as String? ?? '';
  return SiteArticle(
    title: title,
    summary: _cleanText(value['excerpt'] as String? ?? ''),
    link: '$_siteUrl/article/${Uri.encodeComponent(slug)}',
    date: DateTime.tryParse(value['published_at'] as String? ?? '')?.toLocal(),
    imageUrl: imageUrl,
    slug: slug,
    contentHtml: '$intro\n$body'.trim(),
  );
}

class _PrayerPostCard extends StatelessWidget {
  const _PrayerPostCard({required this.post, required this.onTap});

  final SiteArticle post;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(20),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.fromLTRB(17, 16, 15, 15),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE8EDF1)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _goldSoft,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.favorite_rounded, color: _gold, size: 11),
                      SizedBox(width: 5),
                      Text(
                        'МОЛИТВЕНА ВЕРИГА'.tr,
                        style: TextStyle(
                          color: _blue,
                          fontSize: 9,
                          letterSpacing: 0.45,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                if (post.date != null)
                  Text(
                    _bulgarianDate(post.date!),
                    style: const TextStyle(color: _muted, fontSize: 11),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (post.imageUrl != null) ...[
                  _ArticleThumbnail(imageUrl: post.imageUrl, size: 78),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        post.title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _ink,
                          fontSize: 15,
                          height: 1.32,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (post.summary.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          post.summary,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _muted,
                            height: 1.4,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            _ArticleActionButton(
              label: 'Прочети публикацията'.tr,
              onPressed: onTap,
            ),
          ],
        ),
      ),
    ),
  );
}

class _NewsPostCard extends StatelessWidget {
  const _NewsPostCard({required this.post, required this.onTap});

  final SiteArticle post;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(21),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(21),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(21),
          border: Border.all(color: const Color(0xFFE7EDF1)),
          boxShadow: [
            BoxShadow(
              color: _ink.withValues(alpha: 0.035),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _goldSoft,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.auto_awesome_rounded, color: _gold, size: 12),
                      SizedBox(width: 5),
                      Text(
                        'НОВИНИ'.tr,
                        style: TextStyle(
                          color: _blue,
                          fontSize: 9,
                          letterSpacing: 0.55,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                if (post.date != null)
                  Text(
                    _bulgarianDate(post.date!),
                    style: const TextStyle(color: _muted, fontSize: 10),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ArticleThumbnail(imageUrl: post.imageUrl, size: 88),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        post.title,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _ink,
                          fontSize: 15,
                          height: 1.32,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (post.summary.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          post.summary,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _muted,
                            height: 1.4,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            _ArticleActionButton(
              label: 'Прочети публикацията'.tr,
              onPressed: onTap,
            ),
          ],
        ),
      ),
    ),
  );
}

class _ArticleThumbnail extends StatelessWidget {
  const _ArticleThumbnail({required this.imageUrl, required this.size});

  final Uri? imageUrl;
  final double size;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(15),
    child: Container(
      width: size,
      height: size,
      color: _goldSoft,
      child: imageUrl == null
          ? const Icon(Icons.auto_awesome_rounded, color: _gold, size: 26)
          : Image.network(
              imageUrl.toString(),
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => const Center(
                child: Icon(Icons.image_not_supported_rounded, color: _gold),
              ),
            ),
    ),
  );
}

class _ArticleActionButton extends StatelessWidget {
  const _ArticleActionButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton.tonalIcon(
    onPressed: onPressed,
    icon: const Icon(Icons.menu_book_rounded, size: 16),
    label: Text(
      label,
      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
    ),
    style: FilledButton.styleFrom(
      foregroundColor: _blue,
      backgroundColor: _goldSoft,
      minimumSize: const Size(0, 39),
      padding: const EdgeInsets.symmetric(horizontal: 13),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}

enum _ArticleBlockKind { paragraph, heading, quotation, listItem, image }

class _ArticleBlock {
  const _ArticleBlock({
    required this.kind,
    this.text = '',
    this.level = 0,
    this.marker,
    this.imageUrl,
  });

  final _ArticleBlockKind kind;
  final String text;
  final int level;
  final String? marker;
  final Uri? imageUrl;
}

class SiteArticleScreen extends StatefulWidget {
  const SiteArticleScreen({required this.post, super.key});

  final SiteArticle post;

  @override
  State<SiteArticleScreen> createState() => _SiteArticleScreenState();
}

class _SiteArticleScreenState extends State<SiteArticleScreen> {
  late Future<List<_ArticleBlock>> _article;

  @override
  void initState() {
    super.initState();
    _article = _loadArticle();
  }

  Future<List<_ArticleBlock>> _loadArticle() async {
    final articleUri = Uri.tryParse(widget.post.link);
    if (articleUri == null) throw const FormatException('Невалиден адрес.');
    final uri = articleUri.hasScheme
        ? articleUri
        : Uri.parse(_siteUrl).resolveUri(articleUri);
    var articleHtml = widget.post.contentHtml ?? '';
    var loadedFromApi = false;

    if (widget.post.slug != null) {
      try {
        final response = await SiteApi().getData(
          'articles/${Uri.encodeComponent(widget.post.slug!)}',
        );
        final data = response['data'];
        if (data is Map<String, dynamic>) {
          final intro = data['intro_html'] as String? ?? '';
          final body = data['body'] as String? ?? '';
          final completeContent = '$intro\n$body'.trim();
          if (completeContent.isNotEmpty) {
            articleHtml = completeContent;
            loadedFromApi = true;
          }
        }
      } catch (_) {
        // The HTML reader remains available while the new site rolls out.
      }
    }

    if (!loadedFromApi) {
      final response = await http
          .get(uri, headers: const {'Accept': 'text/html'})
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        throw Exception('Сайтът върна код ${response.statusCode}.');
      }
      articleHtml = response.body;
    }

    final document = html_parser.parse(articleHtml);
    final articleBody = loadedFromApi
        ? document.body
        : document.querySelector('[itemprop="articleBody"]') ??
              document.querySelector('.articleBody') ??
              document.querySelector('.com-content-article__body') ??
              document.querySelector('.item-page') ??
              document.querySelector('article');
    if (articleBody == null) {
      throw const FormatException('Не намерихме текста на публикацията.');
    }

    final blocks = <_ArticleBlock>[];

    void addTextBlock(_ArticleBlockKind kind, html.Node node, {int level = 0}) {
      final text = _cleanArticleText(_plainArticleText(node));
      if (text.isNotEmpty) {
        blocks.add(_ArticleBlock(kind: kind, text: text, level: level));
      }
    }

    void visit(html.Node node) {
      if (node is html.Text) {
        final text = node.data.replaceAll('\u00a0', ' ').trim();
        if (text.isNotEmpty) {
          blocks.add(
            _ArticleBlock(kind: _ArticleBlockKind.paragraph, text: text),
          );
        }
        return;
      }
      if (node is! html.Element) return;

      final tag = node.localName;
      if (tag == 'script' || tag == 'style' || tag == 'noscript') return;
      if (tag != null && RegExp(r'^h[1-6]$').hasMatch(tag)) {
        addTextBlock(
          _ArticleBlockKind.heading,
          node,
          level: int.tryParse(tag.substring(1)) ?? 2,
        );
        return;
      }
      if (tag == 'p') {
        addTextBlock(_ArticleBlockKind.paragraph, node);
        return;
      }
      if (tag == 'blockquote') {
        addTextBlock(_ArticleBlockKind.quotation, node);
        return;
      }
      if (tag == 'ul' || tag == 'ol') {
        var index = 0;
        for (final child in node.children.where(
          (element) => element.localName == 'li',
        )) {
          index++;
          final text = _cleanArticleText(_plainArticleText(child));
          if (text.isNotEmpty) {
            blocks.add(
              _ArticleBlock(
                kind: _ArticleBlockKind.listItem,
                text: text,
                marker: tag == 'ol' ? '$index.' : '•',
              ),
            );
          }
        }
        return;
      }
      if (tag == 'img') {
        final rawUrl = node.attributes['src'] ?? node.attributes['data-src'];
        if (rawUrl != null && rawUrl.trim().isNotEmpty) {
          final imageUrl = (loadedFromApi ? Uri.parse(SiteApi.baseUrl) : uri)
              .resolve(rawUrl.trim());
          if (imageUrl.scheme == 'http' || imageUrl.scheme == 'https') {
            blocks.add(
              _ArticleBlock(
                kind: _ArticleBlockKind.image,
                imageUrl: imageUrl,
                text: node.attributes['alt']?.trim() ?? '',
              ),
            );
          }
        }
        return;
      }

      for (final child in node.nodes) {
        visit(child);
      }
    }

    for (final child in articleBody.nodes) {
      visit(child);
    }

    final normalizedTitle = _normalizeArticleText(widget.post.title);
    if (blocks.isNotEmpty &&
        blocks.first.kind == _ArticleBlockKind.heading &&
        _normalizeArticleText(blocks.first.text) == normalizedTitle) {
      blocks.removeAt(0);
    }
    if (blocks.isEmpty) {
      final text = _cleanArticleText(_plainArticleText(articleBody));
      if (text.isNotEmpty) {
        blocks.add(
          _ArticleBlock(kind: _ArticleBlockKind.paragraph, text: text),
        );
      }
    }
    if (blocks.isEmpty) {
      throw const FormatException('Публикацията няма текст за показване.');
    }
    return blocks;
  }

  void _retry() => setState(() => _article = _loadArticle());

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        tooltip: 'Назад'.tr,
        onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      title: Text(
        'Публикация'.tr,
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    body: SafeArea(
      top: false,
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(23, 16, 23, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(
                      color: _goldSoft,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.volunteer_activism_rounded,
                      color: _gold,
                    ),
                  ),
                  const SizedBox(height: 17),
                  if (widget.post.date != null)
                    Text(
                      _bulgarianDate(widget.post.date!),
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    widget.post.title,
                    style: const TextStyle(
                      color: _ink,
                      fontSize: 25,
                      height: 1.22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (widget.post.imageUrl != null) ...[
                    const SizedBox(height: 17),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Image.network(
                        widget.post.imageUrl.toString(),
                        width: double.infinity,
                        height: 205,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) =>
                            const SizedBox.shrink(),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          FutureBuilder<List<_ArticleBlock>>(
            future: _article,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(strokeWidth: 2.5),
                        SizedBox(height: 14),
                        Text(
                          'Зареждаме пълния текст…'.tr,
                          style: TextStyle(color: _muted, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                );
              }
              if (snapshot.hasError) {
                return SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 2, 20, 28),
                    child: _ArticleLoadError(
                      summary: widget.post.summary,
                      onRetry: _retry,
                    ),
                  ),
                );
              }

              final blocks = snapshot.data ?? const <_ArticleBlock>[];
              return SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate((context, index) {
                    if (index == blocks.length) {
                      return Padding(
                        padding: EdgeInsets.fromLTRB(4, 17, 4, 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.auto_awesome_rounded,
                              color: _gold,
                              size: 15,
                            ),
                            SizedBox(width: 7),
                            Text(
                              'Светлина, мир и любов'.tr,
                              style: TextStyle(color: _muted, fontSize: 12),
                            ),
                          ],
                        ),
                      );
                    }
                    return _ArticleBlockView(block: blocks[index]);
                  }, childCount: blocks.length + 1),
                ),
              );
            },
          ),
        ],
      ),
    ),
  );
}

class _ArticleLoadError extends StatelessWidget {
  const _ArticleLoadError({required this.summary, required this.onRetry});

  final String summary;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(19),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(21),
      border: Border.all(color: const Color(0xFFE8EDF1)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.cloud_off_outlined, color: _cyan, size: 28),
        const SizedBox(height: 10),
        Text(
          'Не успяхме да заредим пълния текст'.tr,
          style: TextStyle(
            color: _ink,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          'Провери връзката си и опитай отново.'.tr,
          style: TextStyle(color: _muted, fontSize: 13, height: 1.4),
        ),
        const SizedBox(height: 13),
        FilledButton.tonalIcon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded, size: 17),
          label: Text('Опитай пак'.tr),
        ),
        if (summary.isNotEmpty) ...[
          const Divider(height: 26),
          Text(
            summary,
            style: const TextStyle(
              color: Color(0xFF536477),
              height: 1.6,
              fontSize: 14,
            ),
          ),
        ],
      ],
    ),
  );
}

class _ArticleBlockView extends StatelessWidget {
  const _ArticleBlockView({required this.block});

  final _ArticleBlock block;

  @override
  Widget build(BuildContext context) {
    switch (block.kind) {
      case _ArticleBlockKind.heading:
        return Padding(
          padding: const EdgeInsets.fromLTRB(2, 15, 2, 7),
          child: SelectableText(
            block.text,
            style: TextStyle(
              color: _ink,
              fontSize: block.level <= 2 ? 19 : 16,
              height: 1.35,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
      case _ArticleBlockKind.quotation:
        return Container(
          margin: const EdgeInsets.symmetric(vertical: 7),
          padding: const EdgeInsets.fromLTRB(16, 13, 15, 13),
          decoration: BoxDecoration(
            color: _goldSoft,
            borderRadius: BorderRadius.circular(15),
            border: const Border(left: BorderSide(color: _gold, width: 3)),
          ),
          child: SelectableText(
            block.text,
            style: const TextStyle(
              color: _ink,
              height: 1.55,
              fontSize: 14,
              fontStyle: FontStyle.italic,
            ),
          ),
        );
      case _ArticleBlockKind.listItem:
        return Padding(
          padding: const EdgeInsets.fromLTRB(3, 3, 3, 7),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 25,
                child: Text(
                  block.marker ?? '•',
                  style: const TextStyle(
                    color: _gold,
                    height: 1.6,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Expanded(
                child: SelectableText(
                  block.text,
                  style: const TextStyle(
                    color: Color(0xFF536477),
                    height: 1.65,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
        );
      case _ArticleBlockKind.image:
        if (block.imageUrl == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(17),
            child: Image.network(
              block.imageUrl.toString(),
              fit: BoxFit.contain,
              loadingBuilder: (context, child, progress) => progress == null
                  ? child
                  : const SizedBox(
                      height: 150,
                      child: Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
              errorBuilder: (context, error, stackTrace) =>
                  const SizedBox.shrink(),
            ),
          ),
        );
      case _ArticleBlockKind.paragraph:
        return Padding(
          padding: const EdgeInsets.fromLTRB(2, 3, 2, 11),
          child: SelectableText(
            block.text,
            style: const TextStyle(
              color: Color(0xFF536477),
              height: 1.7,
              fontSize: 15,
            ),
          ),
        );
    }
  }
}

String _plainArticleText(html.Node node) {
  if (node is html.Text) return node.data;
  if (node is! html.Element) return '';
  final tag = node.localName;
  if (tag == 'script' || tag == 'style' || tag == 'noscript') return '';
  if (tag == 'br') return '\n';
  final text = node.nodes.map(_plainArticleText).join();
  if (tag == 'li') return '$text\n';
  if (tag == 'p' || (tag != null && RegExp(r'^h[1-6]$').hasMatch(tag))) {
    return '$text\n\n';
  }
  return text;
}

String _cleanArticleText(String value) => value
    .replaceAll('\u00a0', ' ')
    .replaceAll(RegExp(r'[ \t\r\f]+'), ' ')
    .replaceAll(RegExp(r' *\n *'), '\n')
    .replaceAll(RegExp(r'\n{3,}'), '\n\n')
    .trim();

String _normalizeArticleText(String value) =>
    value.replaceAll('\u00a0', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

Uri? _resolveSiteUri(String value, {String baseUrl = _siteUrl}) {
  final parsed = Uri.tryParse(value.trim());
  if (parsed == null) return null;
  final resolved = parsed.hasScheme
      ? parsed
      : Uri.parse(baseUrl).resolveUri(parsed);
  if (resolved.scheme != 'http' && resolved.scheme != 'https') return null;
  return resolved;
}

String _articleUriKey(Uri uri) {
  final path = uri.path.replaceAll(RegExp(r'/+$'), '');
  return '${uri.scheme}://${uri.authority}$path';
}

DateTime? _parseSiteDate(String value) {
  final match = RegExp(r'^(\d{1,2})\.(\d{1,2})\.(\d{4})$')
      .firstMatch(value.trim());
  if (match == null) return null;
  final day = int.tryParse(match.group(1)!);
  final month = int.tryParse(match.group(2)!);
  final year = int.tryParse(match.group(3)!);
  if (day == null || month == null || year == null) return null;
  try {
    return DateTime(year, month, day);
  } on ArgumentError {
    return null;
  }
}

Uri? _firstImageUrl(String htmlSnippet) {
  if (htmlSnippet.trim().isEmpty) return null;
  final image = html_parser.parse(htmlSnippet).querySelector('img');
  final source = image?.attributes['src'] ?? image?.attributes['data-src'];
  if (source == null || source.trim().isEmpty) return null;
  return _resolveSiteUri(source);
}

DateTime? _parseBulgarianNewsDate(String value) {
  final match = RegExp(
    r'(\d{1,2})\s+([А-Яа-я\.]+)\s+(\d{4})(?:\s+(\d{1,2}):(\d{2}))?',
  ).firstMatch(value.trim());
  if (match == null) return null;

  final monthToken = match.group(2)!.toLowerCase().replaceAll('.', '');
  const months = <String, int>{
    'яну': 1,
    'фев': 2,
    'мар': 3,
    'апр': 4,
    'май': 5,
    'юни': 6,
    'юли': 7,
    'авг': 8,
    'сеп': 9,
    'окт': 10,
    'ное': 11,
    'дек': 12,
  };
  int? month;
  for (final entry in months.entries) {
    if (monthToken.startsWith(entry.key)) {
      month = entry.value;
      break;
    }
  }
  if (month == null) return null;

  return DateTime(
    int.parse(match.group(3)!),
    month,
    int.parse(match.group(1)!),
    int.tryParse(match.group(4) ?? '') ?? 0,
    int.tryParse(match.group(5) ?? '') ?? 0,
  );
}

String _bulgarianDateTime(DateTime date) {
  final local = date.toLocal();
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${AppStrings.date(local)} · $hour:$minute';
}

String _cleanText(String value) => value
    .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), ' ')
    .replaceAll(RegExp(r'</p\s*>', caseSensitive: false), ' ')
    .replaceAll(RegExp(r'<[^>]*>'), ' ')
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&#160;', ' ')
    .replaceAll('&amp;', '&')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll('&apos;', "'")
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

DateTime? _parseFeedDate(String raw) {
  final value = raw.trim();
  if (value.isEmpty) return null;
  try {
    final withoutWeekday = value.replaceFirst(RegExp(r'^[A-Za-z]{3},\s*'), '');
    return DateTime.parse(withoutWeekday).toLocal();
  } on FormatException {
    return null;
  }
}

String _bulgarianDate(DateTime date) {
  return AppStrings.date(date);
}
