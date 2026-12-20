import 'package:flutter/material.dart';
import 'package:kifdamari/settings/data_backup_setting.dart';
import 'package:kifdamari/settings/default_color_setting.dart';
import 'package:kifdamari/settings/default_save_location_setting.dart';
import 'package:kifdamari/settings/dial_degrees_per_move_setting.dart';
import 'package:kifdamari/settings/font_size_setting.dart';
import 'package:kifdamari/settings/home_header_setting.dart';
import 'package:kifdamari/settings/home_view_mode_setting.dart';
import 'package:kifdamari/settings/kif_reward_setting.dart';
import 'package:kifdamari/settings/kif_template_setting.dart';
import 'package:kifdamari/settings/thumbnail_size_setting.dart';
import 'package:kifdamari/settings/tree_scroll_speed_setting.dart';
import 'package:kifdamari/widgets/app_settings.dart';

class SettingPage extends StatelessWidget {
  const SettingPage({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings();

    return Scaffold(
      appBar: AppBar(
        title: const Text('設定'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      backgroundColor: const Color(0XFFF1F1F5),
      body: SafeArea(
        child: ValueListenableBuilder(
          valueListenable: settings.listenable,
          builder: (context, box, child) {
            return ListView(
              padding: const EdgeInsets.all(16.0),
              children: [
                _buildSectionTitle('ホーム画面'),

                HomeHeaderSetting(settings: settings),

                KifRewardSetting(settings: settings),

                ThumbnailSizeSetting(settings: settings),

                DefaultColorSetting(settings: settings),

                HomeViewModeSetting(settings: settings),

                const SizedBox(height: 12),

                _buildSectionTitle('棋譜追加'),

                KifTemplateSetting(settings: settings),

                const SizedBox(height: 12),

                _buildSectionTitle('棋譜の保存'),

                DefaultSaveLocationSetting(settings: settings),

                const SizedBox(height: 12),

                _buildSectionTitle('棋譜再生画面'),

                FontSizeSetting(settings: settings),

                TreeScrollSpeedSetting(settings: settings),

                DialDegreesPerMoveSetting(settings: settings),

                const SizedBox(height: 12),

                _buildSectionTitle('データ'),

                const DataBackupSetting(),

              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8, top: 8),
      child: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.black54)),
    );
  }
}
