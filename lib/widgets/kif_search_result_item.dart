import 'package:flutter/material.dart';
import 'package:kifdamari/database/entity/kif_entity.dart';
import 'package:kifdamari/pages/home_page.dart';
import 'package:kifdamari/widgets/kif_item_widget.dart';
import 'package:kifdamari/widgets/kif_list_item.dart';

/// ホーム検索の結果カード。所属タブ名を小さく表示し、タップで再生画面を開く。
class KifSearchResultItem extends StatelessWidget {
  final KifEntity kif;
  final String tabTitle;
  final VoidCallback onTap;
  final bool isGrid;

  const KifSearchResultItem({
    super.key,
    required this.kif,
    required this.tabTitle,
    required this.onTap,
    this.isGrid = false,
  });

  @override
  Widget build(BuildContext context) {
    if (isGrid) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: KifGridItem(
              kif: kif,
              mode: AppMode.normal,
              onRefresh: () {},
              onTap: onTap,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 2, 2, 0),
            child: _buildTabTitle(),
          ),
        ],
      );
    }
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
              child: _buildTabTitle(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabTitle() {
    return Text(
      tabTitle,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        fontSize: 11,
        color: Colors.black45,
      ),
    );
  }
}
