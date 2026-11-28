import 'dart:async';
import 'package:flutter/material.dart';
import 'package:kifdamari/widgets/reward_ad_manager.dart';
import 'package:kifdamari/widgets/app_settings.dart';
import 'package:kifdamari/widgets/constants.dart';

class KifRewardSetting extends StatelessWidget {
  final AppSettings settings;

  const KifRewardSetting({
    super.key,
    required this.settings,
  });

  @override
  Widget build(BuildContext context) {
    final rawValue = settings.get('kifLimit');
    final kifLimit = (rawValue ?? defaultKifLimit) as int;

    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        title: const Text(
          '追加できる棋譜の上限数を増やす',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: Colors.black87),
        ),
        subtitle: Text(
          '現在の設定: 最大 $kifLimit 個',
          style: const TextStyle(color: Colors.grey, fontSize: 13),
        ),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
        onTap: () {
          RewardAdManager().loadAd();
          
          showConfirmationDialog(context);
        },
      ),
    );
  }

  void showConfirmationDialog(BuildContext context) {
    final adManager = RewardAdManager();

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext dialogContext) {
        return _KifRewardDialog(
          adManager: adManager,
          onWatchPressed: () {
            Navigator.pop(dialogContext);
            _showAdAndGrantReward(context);
          },
        );
      },
    );
  }

  void _showAdAndGrantReward(BuildContext context) {
    final adManager = RewardAdManager();

    adManager.showAd(
      onRewardEarned: () {
        final rawValue = settings.get('kifLimit');
        final currentLimit = (rawValue ?? defaultKifLimit) as int;
        final newLimit = currentLimit + addKifLimit;
        
        settings.set('kifLimit', newLimit);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('棋譜の上限数が $newLimit に増えました')),
        );
      },
      onFailed: () {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('広告の表示に失敗しました。しばらく経ってから再度お試しください。')),
        );
      },
    );
  }
}

class _KifRewardDialog extends StatefulWidget {
  const _KifRewardDialog({
    required this.adManager,
    required this.onWatchPressed,
  });

  final RewardAdManager adManager;
  final VoidCallback onWatchPressed;

  @override
  State<_KifRewardDialog> createState() => _KifRewardDialogState();
}

class _KifRewardDialogState extends State<_KifRewardDialog> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _scheduleAdReadyCheck();
  }

  void _scheduleAdReadyCheck() {
    _timer?.cancel();
    if (widget.adManager.isAdReady) return;
    _timer = Timer(const Duration(seconds: 1), () {
      if (!mounted) return;
      setState(() {});
      _scheduleAdReadyCheck();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isReady = widget.adManager.isAdReady;

    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28.0),
      ),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24.0, 32.0, 24.0, 24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '棋譜上限数の拡張',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '動画広告を最後まで視聴すると、追加できる棋譜の上限数が$addKifLimitつ増えます。',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                  textAlign: TextAlign.center,
                ),
                if (!isReady) ...[
                  const SizedBox(height: 16),
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ]
              ],
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 12,
                runSpacing: 12,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.black87,
                      side: const BorderSide(
                        color: Color(0xFFCCCCCC),
                        width: 1.5,
                      ),
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                    ),
                    child: const Text(
                      'キャンセル',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: isReady ? widget.onWatchPressed : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF222222),
                      foregroundColor: Colors.white,
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                    ),
                    child: Text(
                      isReady ? '視聴して増やす' : '広告を準備中...',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
