import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../core/app_strings.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({
    required this.onOpenNews,
    required this.onOpenPanevritmia,
    required this.onOpenSaved,
    required this.onOpenSettings,
    required this.onOpenFeedback,
    super.key,
  });

  final VoidCallback onOpenNews;
  final VoidCallback onOpenPanevritmia;
  final WidgetBuilder onOpenSaved;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenFeedback;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('Още'.tr)),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Духовна светлина'.tr,
          style: TextStyle(
            color: AppColors.ink,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Карта, запазени мисли и лични настройки.'.tr,
          style: TextStyle(color: AppColors.muted),
        ),
        const SizedBox(height: 18),
        _MoreCard(
          icon: Icons.article_rounded,
          title: 'Новини'.tr,
          subtitle: 'Последни публикации от сайта'.tr,
          onTap: onOpenNews,
        ),
        const SizedBox(height: 10),
        _MoreCard(
          icon: Icons.adjust_rounded,
          title: 'Паневритмия'.tr,
          subtitle: 'Места за игра и контакти'.tr,
          onTap: onOpenPanevritmia,
        ),
        const SizedBox(height: 10),
        _MoreCard(
          icon: Icons.bookmarks_rounded,
          title: 'Запазени мисли'.tr,
          subtitle: 'Твоите любими мисли по дата'.tr,
          onTap: () =>
              Navigator.of(context)
                  .push(MaterialPageRoute(builder: onOpenSaved)),
        ),
        const SizedBox(height: 10),
        _MoreCard(
          icon: Icons.settings_rounded,
          title: 'Настройки'.tr,
          subtitle: 'Известия и съвместимост'.tr,
          onTap: onOpenSettings,
        ),
        const SizedBox(height: 10),
        _MoreCard(
          icon: Icons.chat_bubble_outline_rounded,
          title: 'Обратна връзка'.tr,
          subtitle: 'Изпрати въпрос или предложение до екипа'.tr,
          onTap: onOpenFeedback,
        ),
      ],
    ),
  );
}

class _MoreCard extends StatelessWidget {
  const _MoreCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: Color(0xFFE2E8ED)),
    ),
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      leading: CircleAvatar(
        backgroundColor: AppColors.gold.withValues(alpha: .14),
        child: Icon(icon, color: AppColors.blue),
      ),
      title: Text(
        title,
        style: const TextStyle(
          color: AppColors.ink,
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(subtitle, style: const TextStyle(color: AppColors.muted)),
      trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.blue),
      onTap: onTap,
    ),
  );
}
