import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../core/app_strings.dart';
import '../notifications/push_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({required this.pushService, super.key});

  final PushService pushService;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late bool _enabled = widget.pushService.enabled;
  bool _working = false;

  Future<void> _setEnabled(bool value) async {
    setState(() => _working = true);
    try {
      if (value) {
        final enabled = await widget.pushService.enable();
        if (!mounted) return;
        setState(() => _enabled = enabled);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              enabled
                  ? 'Известията са включени.'.tr
                  : 'Не успяхме да включим известията. Провери разрешението в Android настройките.'
                        .tr,
            ),
          ),
        );
      } else {
        await widget.pushService.disable();
        if (mounted) setState(() => _enabled = false);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Не успяхме да запазим настройката. Опитай отново.'.tr,
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('Настройки'.tr)),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFFE2E8ED)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.notifications_active_outlined,
                    color: AppColors.gold,
                  ),
                  SizedBox(width: 10),
                  Text(
                    'Известия'.tr,
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text('Събития от календара'.tr),
                subtitle: Text(
                  widget.pushService.configured
                      ? 'Изпращаме известие преди избрани събития.'.tr
                      : 'Ще се активира след свързване на Firebase към приложението.'
                            .tr,
                ),
                value: _enabled,
                onChanged: widget.pushService.configured && !_working
                    ? _setEnabled
                    : null,
              ),
              if (_working) const LinearProgressIndicator(),
              if (!widget.pushService.configured) ...[
                const SizedBox(height: 6),
                Text(
                  'Сега известията не са налични, защото проектът Firebase още не е създаден. Останалите части на приложението работят без тази настройка.'
                      .tr,
                  style: TextStyle(color: AppColors.muted, fontSize: 13),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        _InfoTile(
          icon: Icons.phone_android_rounded,
          title: 'Съвместимост с Android'.tr,
          body: 'На Android 13 и по-нови системи приложението ще поиска разрешение за известия. На Android 8–12 известията се управляват и от настройките на телефона.'
              .tr,
        ),
        const SizedBox(height: 10),
        _InfoTile(
          icon: Icons.cloud_outlined,
          title: 'По-стари устройства'.tr,
          body: 'Съдържанието на приложението е достъпно и без push. Firebase доставя известия на Android 7 и по-нови устройства с Google Play services; Android 6 и по-стари не получават надеждни FCM известия.'
              .tr,
        ),
      ],
    ),
  );
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFE2E8ED)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppColors.blue),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                body,
                style: const TextStyle(color: AppColors.muted, height: 1.4),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
