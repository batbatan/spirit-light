import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/app_colors.dart';
import '../../core/app_strings.dart';
import '../../core/site_api.dart';

class MusicScreen extends StatefulWidget {
  const MusicScreen({super.key, this._api});

  final SiteApi? _api;

  @override
  State<MusicScreen> createState() => _MusicScreenState();
}

class _MusicScreenState extends State<MusicScreen> {
  late final SiteApi _api = widget._api ?? SiteApi();
  String _section = 'music';
  bool _loading = true;
  String? _error;
  List<_Playlist> _playlists = [];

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
      final response = await _api.getData(
        'music/playlists',
        query: {'section': _section},
      );
      final raw = response['data'];
      final data = raw is List
          ? raw.whereType<Map>().map(_Playlist.fromJson).toList()
          : <_Playlist>[];
      if (!mounted) return;
      setState(() {
        _playlists = data;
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

  void _selectSection(String section) {
    if (_section == section) return;
    setState(() => _section = section);
    _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('Музика'.tr)),
    body: RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.ink, AppColors.blue],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.music_note_rounded,
                  color: Color(0xFFFFD894),
                  size: 32,
                ),
                SizedBox(width: 14),
                Expanded(
                  child: Text(
                    'Музика и Паневритмия'.tr,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(
                value: 'music',
                label: Text('Музика'.tr),
                icon: Icon(Icons.headphones_rounded),
              ),
              ButtonSegment(
                value: 'panevritmia',
                label: Text('Паневритмия'.tr),
                icon: Icon(Icons.adjust_rounded),
              ),
            ],
            selected: {_section},
            onSelectionChanged: (value) => _selectSection(value.first),
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
          ),
          const SizedBox(height: 16),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            _MusicMessage(message: _error!, onRetry: _load)
          else if (_playlists.isEmpty)
            _MusicMessage(
              message: 'В момента няма публикувани плейлисти в този раздел.'.tr,
            )
          else
            ..._playlists.map((playlist) => _PlaylistCard(playlist: playlist)),
          const SizedBox(height: 8),
          Text(
            'Плейлистите се възпроизвеждат от SoundCloud. Интернет връзка е необходима.'
                .tr,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted, fontSize: 12),
          ),
        ],
      ),
    ),
  );
}

class _Playlist {
  const _Playlist({
    required this.title,
    required this.description,
    required this.embedUrl,
  });

  final String title;
  final String description;
  final String embedUrl;

  factory _Playlist.fromJson(Map raw) {
    final value = Map<String, dynamic>.from(raw);
    return _Playlist(
      title: value['title'] as String? ?? 'Плейлист'.tr,
      description: value['description'] as String? ?? '',
      embedUrl: value['embed_url'] as String? ?? '',
    );
  }
}

class _PlaylistCard extends StatefulWidget {
  const _PlaylistCard({required this.playlist});

  final _Playlist playlist;

  @override
  State<_PlaylistCard> createState() => _PlaylistCardState();
}

class _PlaylistCardState extends State<_PlaylistCard> {
  late final WebViewController _controller;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.transparent)
      ..loadRequest(Uri.parse(widget.playlist.embedUrl));
  }

  @override
  Widget build(BuildContext context) => Container(
    height: 330,
    margin: const EdgeInsets.only(bottom: 14),
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFE2E8ED)),
      boxShadow: [
        BoxShadow(
          color: AppColors.ink.withValues(alpha: .05),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 15, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.playlist.title,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
              if (widget.playlist.description.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  widget.playlist.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.muted),
                ),
              ],
            ],
          ),
        ),
        Expanded(child: WebViewWidget(controller: _controller)),
      ],
    ),
  );
}

class _MusicMessage extends StatelessWidget {
  const _MusicMessage({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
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
