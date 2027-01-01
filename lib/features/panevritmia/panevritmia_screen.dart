import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/app_colors.dart';
import '../../core/app_strings.dart';
import '../../core/site_api.dart';

Widget _openStreetMapAttribution(BuildContext context) =>
    const Text('© OpenStreetMap contributors');

class PanevritmiaScreen extends StatefulWidget {
  const PanevritmiaScreen({super.key, this._api});

  final SiteApi? _api;

  @override
  State<PanevritmiaScreen> createState() => _PanevritmiaScreenState();
}

class _PanevritmiaScreenState extends State<PanevritmiaScreen> {
  late final SiteApi _api = widget._api ?? SiteApi();
  bool _loading = true;
  String? _error;
  List<_Location> _locations = [];
  List<_Location> _mapLocations = [];
  _Location? _selected;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await _api.getData('panevritmia/locations');
      final raw = response['data'];
      final locations = raw is List
          ? raw.whereType<Map>().map(_Location.fromJson).toList()
          : <_Location>[];
      if (!mounted) return;
      setState(() {
        _locations = locations;
        _mapLocations = locations
            .where((location) => location.point != null)
            .toList();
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

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('Паневритмия'.tr)),
    body: RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Container(
            height: 330,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFE1E7EC)),
            ),
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(_error!, textAlign: TextAlign.center),
                    ),
                  )
                : _mapLocations.isEmpty
                ? Center(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Text(
                        'Картата ще се покаже, когато местата имат координати. Всички места са достъпни в списъка по-долу.'
                            .tr,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : FlutterMap(
                    options: MapOptions(
                      initialCenter:
                          _selected?.point ??
                          _mapLocations.first.point ??
                          const LatLng(42.6977, 23.3219),
                      initialZoom: 5.2,
                      onTap: (_, _) => setState(() => _selected = null),
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.example.hello_world',
                      ),
                      MarkerLayer(
                        markers: _mapLocations
                            .map(
                              (location) => Marker(
                                point: location.point!,
                                width: 44,
                                height: 48,
                                child: IconButton(
                                  padding: EdgeInsets.zero,
                                  onPressed: () =>
                                      setState(() => _selected = location),
                                  icon: const Icon(
                                    Icons.location_on_rounded,
                                    color: AppColors.blue,
                                    size: 42,
                                  ),
                                  tooltip: location.name,
                                ),
                              ),
                            )
                            .toList(),
                      ),
                      const ExpandableAttributionLayer(
                        alignment: Alignment.bottomRight,
                        initialExpansionDuration: Duration.zero,
                        expandedBuilder: _openStreetMapAttribution,
                      ),
                    ],
                  ),
          ),
          if (_selected != null) ...[
            const SizedBox(height: 12),
            _LocationCard(location: _selected!),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Места за игра'.tr,
                  style: TextStyle(
                    fontSize: 20,
                    color: AppColors.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '${_locations.length}',
                style: const TextStyle(color: AppColors.muted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_error != null)
            TextButton(onPressed: _load, child: Text('Зареди отново'.tr)),
          ..._locations.map(
            (location) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => setState(() => _selected = location),
                child: _LocationCard(location: location),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Location {
  const _Location({
    required this.name,
    required this.region,
    required this.address,
    required this.schedule,
    required this.phone,
    required this.email,
    required this.website,
    required this.latitude,
    required this.longitude,
  });

  final String name;
  final String region;
  final String address;
  final String schedule;
  final String phone;
  final String email;
  final String website;
  final double? latitude;
  final double? longitude;
  LatLng? get point => latitude == null || longitude == null
      ? null
      : LatLng(latitude!, longitude!);

  factory _Location.fromJson(Map raw) {
    final value = Map<String, dynamic>.from(raw);
    return _Location(
      name: value['name'] as String? ?? '',
      region: value['region'] as String? ?? '',
      address: value['address'] as String? ?? '',
      schedule: value['schedule'] as String? ?? '',
      phone: value['phone'] as String? ?? '',
      email: value['email'] as String? ?? '',
      website: value['website'] as String? ?? '',
      latitude: (value['lat'] as num?)?.toDouble(),
      longitude: (value['lng'] as num?)?.toDouble(),
    );
  }
}

class _LocationCard extends StatelessWidget {
  const _LocationCard({required this.location});

  final _Location location;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFE1E7EC)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          location.name,
          style: const TextStyle(
            color: AppColors.ink,
            fontWeight: FontWeight.w700,
            fontSize: 16,
          ),
        ),
        if (location.region.isNotEmpty)
          Text(
            location.region,
            style: const TextStyle(
              color: AppColors.blue,
              fontWeight: FontWeight.w600,
            ),
          ),
        if (location.address.isNotEmpty)
          _detail(Icons.place_outlined, location.address),
        if (location.schedule.isNotEmpty)
          _detail(Icons.schedule_rounded, location.schedule),
        if (location.phone.isNotEmpty)
          _detail(Icons.phone_outlined, location.phone),
        if (location.email.isNotEmpty)
          _detail(Icons.mail_outline, location.email),
        if (location.website.isNotEmpty)
          _detail(Icons.language_rounded, location.website),
      ],
    ),
  );

  Widget _detail(IconData icon, String text) => Padding(
    padding: const EdgeInsets.only(top: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17, color: AppColors.gold),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: const TextStyle(color: AppColors.ink)),
        ),
      ],
    ),
  );
}
