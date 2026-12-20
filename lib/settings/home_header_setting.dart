import 'package:flutter/material.dart';
import 'package:kifdamari/widgets/app_settings.dart';

class HomeHeaderSetting extends StatelessWidget {
  final AppSettings settings;

  const HomeHeaderSetting({
    super.key,
    required this.settings,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Column(
        children: [
          SwitchListTile(
            key: const ValueKey('home_header_edit_switch'),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            title: const Text(
              '編集',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: Colors.black87),
            ),
            value: settings.showHomeHeaderEdit,
            onChanged: (value) => settings.set('homeHeaderShowEdit', value),
          ),
          SwitchListTile(
            key: const ValueKey('home_header_sort_switch'),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            title: const Text(
              '並び替え',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: Colors.black87),
            ),
            value: settings.showHomeHeaderSort,
            onChanged: (value) => settings.set('homeHeaderShowSort', value),
          ),
          SwitchListTile(
            key: const ValueKey('home_header_delete_switch'),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            title: const Text(
              '削除',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: Colors.black87),
            ),
            value: settings.showHomeHeaderDelete,
            onChanged: (value) => settings.set('homeHeaderShowDelete', value),
          ),
        ],
      ),
    );
  }
}
