import 'package:flutter/material.dart';
import 'package:kifdamari/database/entity/kif_entity.dart';
import 'package:kifdamari/widgets/kif_item_widget.dart';

/// ホーム検索の結果カード。所属タブ名を小さく表示し、タップで再生画面を開く。
class KifSearchResultItem extends StatelessWidget {
  final KifEntity kif;
  final String tabTitle;
  final VoidCallback onTap;

  const KifSearchResultItem({
    super.key,
    required this.kif,
    required this.tabTitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Color(kif.color ?? 0xFFFFFFFF),
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 2),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            KifItemWidget(
              title: kif.title,
              detail: kif.detail,
              imgPath: kif.imgPath,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
              child: Text(
                tabTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  color: Colors.black45,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
