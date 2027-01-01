import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../core/app_strings.dart';
import '../../core/site_api.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key, this._api});

  final SiteApi? _api;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late final SiteApi _api = widget._api ?? SiteApi();
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selectedDay = DateUtils.dateOnly(DateTime.now());
  bool _loading = true;
  String? _error;
  List<_CalendarEvent> _events = [];

  @override
  void initState() {
    super.initState();
    _loadEvents();
  }

  Future<void> _loadEvents() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final first = DateTime(_month.year, _month.month, 1);
    final last = DateTime(_month.year, _month.month + 1, 0);
    try {
      final result = await _api.getData(
        'events',
        query: {'from': _dateKey(first), 'to': _dateKey(last)},
      );
      final raw = result['data'];
      final items = raw is List
          ? raw.whereType<Map>().map(_CalendarEvent.fromJson).toList()
          : <_CalendarEvent>[];
      if (!mounted) return;
      setState(() {
        _events = items;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  void _moveMonth(int offset) {
    setState(() {
      _month = DateTime(_month.year, _month.month + offset);
      _selectedDay = DateTime(_month.year, _month.month, 1);
    });
    _loadEvents();
  }

  @override
  Widget build(BuildContext context) {
    final firstWeekday = DateTime(_month.year, _month.month, 1).weekday - 1;
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final calendarCells = ((firstWeekday + daysInMonth + 6) ~/ 7) * 7;
    final selectedEvents =
        _events
            .where((event) => DateUtils.isSameDay(event.startsAt, _selectedDay))
            .toList()
          ..sort((a, b) => a.startsAt.compareTo(b.startsAt));

    return Scaffold(
      appBar: AppBar(title: Text('Календар'.tr)),
      body: RefreshIndicator(
        onRefresh: _loadEvents,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFFE1E7EC)),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.ink.withValues(alpha: .05),
                    blurRadius: 22,
                    offset: const Offset(0, 9),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        onPressed: () => _moveMonth(-1),
                        icon: const Icon(Icons.chevron_left),
                        tooltip: 'Предишен месец'.tr,
                      ),
                      Expanded(
                        child: Text(
                          AppStrings.monthTitle(_month),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => _moveMonth(1),
                        icon: const Icon(Icons.chevron_right),
                        tooltip: 'Следващ месец'.tr,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (final day in AppStrings.weekdaysShort)
                        Expanded(
                          child: Center(
                            child: Text(
                              day,
                              style: TextStyle(
                                color: AppColors.muted,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: calendarCells,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 7,
                          mainAxisSpacing: 4,
                          crossAxisSpacing: 4,
                        ),
                    itemBuilder: (context, index) {
                      final dayNumber = index - firstWeekday + 1;
                      if (dayNumber < 1 || dayNumber > daysInMonth) {
                        return const SizedBox.shrink();
                      }
                      final date = DateTime(
                        _month.year,
                        _month.month,
                        dayNumber,
                      );
                      final hasEvents = _events.any(
                        (event) => DateUtils.isSameDay(event.startsAt, date),
                      );
                      final isSelected = DateUtils.isSameDay(
                        date,
                        _selectedDay,
                      );
                      final isToday = DateUtils.isSameDay(date, DateTime.now());
                      return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => setState(() => _selectedDay = date),
                        child: Container(
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.blue
                                : isToday
                                ? AppColors.gold.withValues(alpha: .14)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '$dayNumber',
                                style: TextStyle(
                                  color: isSelected
                                      ? Colors.white
                                      : AppColors.ink,
                                  fontWeight: isToday || isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Container(
                                width: 5,
                                height: 5,
                                decoration: BoxDecoration(
                                  color: hasEvents
                                      ? (isSelected
                                            ? Colors.white
                                            : AppColors.gold)
                                      : Colors.transparent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Text(
              '${_selectedDay.day} ${AppStrings.monthTitle(_selectedDay)}',
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(28),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              _MessageCard(message: _error!, onRetry: _loadEvents)
            else if (selectedEvents.isEmpty)
              _MessageCard(message: 'Няма събития за избрания ден.'.tr)
            else
              ...selectedEvents.map((event) => _EventCard(event: event)),
          ],
        ),
      ),
    );
  }
}

class _CalendarEvent {
  const _CalendarEvent({
    required this.title,
    required this.description,
    required this.location,
    required this.startsAt,
    required this.allDay,
    required this.color,
  });

  final String title;
  final String description;
  final String location;
  final DateTime startsAt;
  final bool allDay;
  final Color color;

  factory _CalendarEvent.fromJson(Map raw) {
    final value = Map<String, dynamic>.from(raw);
    final colorHex =
        (value['color'] as String?)?.replaceAll('#', '') ?? '3D6594';
    final parsedColor = int.tryParse(colorHex, radix: 16) ?? 0xFF3D6594;
    return _CalendarEvent(
      title: value['title'] as String? ?? '',
      description: value['description'] as String? ?? '',
      location: value['location'] as String? ?? '',
      startsAt:
          DateTime.tryParse(value['starts_at'] as String? ?? '')?.toLocal() ??
          DateTime.now(),
      allDay: value['all_day'] as bool? ?? false,
      color: Color(
        parsedColor <= 0xFFFFFF ? parsedColor | 0xFF000000 : parsedColor,
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({required this.event});

  final _CalendarEvent event;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFE3E8ED)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 5,
          height: 58,
          decoration: BoxDecoration(
            color: event.color,
            borderRadius: BorderRadius.circular(9),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                event.title,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                event.allDay ? 'През целия ден'.tr : _time(event.startsAt),
                style: const TextStyle(
                  color: AppColors.blue,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (event.location.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  event.location,
                  style: const TextStyle(color: AppColors.muted),
                ),
              ],
              if (event.description.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  event.description,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFE3E8ED)),
    ),
    child: Column(
      children: [
        Text(message, textAlign: TextAlign.center),
        if (onRetry != null)
          TextButton(onPressed: onRetry, child: Text('Опитай отново'.tr)),
      ],
    ),
  );
}

String _dateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

String _time(DateTime date) =>
    '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
