import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

/// 並び替えドラッグ中に使うタブ表示。
///
/// [TabController] のアニメーション値に合わせて、全タブを横方向へ
/// スライドさせながら切り替える。`IndexedStack` と同じく全タブを
/// レイアウトしたまま保持するため、ドラッグ元タブのジオメトリを
/// 失わずにカードを掴んだままタブをまたげる。描画は表示範囲内の
/// タブだけに限定し、スワイプ中の再描画コストを抑える。
///
/// カードを掴んでいないときは、通常モードの `TabBarView` と同じように
/// 横スワイプで前後のタブへ移動できる。
class SortTabSlideView extends StatefulWidget {
  const SortTabSlideView({
    super.key,
    required this.controller,
    required this.children,
    this.swipeEnabled = true,
  });

  final TabController controller;
  final List<Widget> children;

  /// 横スワイプによるタブ移動を有効にするか。
  ///
  /// 並び替えドラッグ中は、ドラッグ操作と競合しないよう親から
  /// false を渡す。
  final bool swipeEnabled;

  @override
  State<SortTabSlideView> createState() => _SortTabSlideViewState();
}

class _SortTabSlideViewState extends State<SortTabSlideView>
    with SingleTickerProviderStateMixin {
  static const Duration _swipeDuration = Duration(milliseconds: 300);
  static const Curve _swipeCurve = Curves.ease;
  static const double _switchDistanceRatio = 0.25;
  static const double _switchVelocity = 500.0;

  /// ドラッグ終了後に、指の位置からタブの定位置へ戻すアニメーション。
  late final AnimationController _settleController;

  double _width = 0;
  bool _dragging = false;
  bool _gestureActive = false;

  /// 指の移動量。毎フレームの再構築を避けるため、setState ではなく
  /// ValueNotifier で AnimatedBuilder にだけ通知する。
  final ValueNotifier<double> _dragOffset = ValueNotifier<double>(0);
  double _settleStartOffset = 0;

  @override
  void initState() {
    super.initState();
    _settleController = AnimationController(
      vsync: this,
      duration: _swipeDuration,
    )..addStatusListener(_handleSettleStatus);
  }

  @override
  void dispose() {
    _settleController
      ..removeStatusListener(_handleSettleStatus)
      ..dispose();
    _dragOffset.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant SortTabSlideView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 並び替えドラッグが始まってスワイプを止める場合は、
    // 進行中のスワイプを打ち切って位置を戻す。
    if (!widget.swipeEnabled && _dragging) {
      _gestureActive = false;
      _settleStartOffset = 0;
      // この直後に build されるため、setState は不要。
      _dragging = false;
    }
  }

  void _handleSettleStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted) {
      _dragOffset.value = 0;
    }
  }

  /// ドラッグ中／戻りアニメーション中に、表示位置へ加える指のオフセット。
  double get _effectiveDragOffset {
    if (_dragging) return _dragOffset.value;
    if (!_settleController.isAnimating) return 0;
    final t = _swipeCurve.transform(_settleController.value);
    return lerpDouble(_settleStartOffset, 0, t)!;
  }

  void _handleDragStart(DragStartDetails details) {
    _gestureActive = false;
    if (!widget.swipeEnabled || widget.children.length < 2) return;
    // 戻りアニメーション中に掴み直すと位置が飛ぶため、完了まで待つ。
    if (_settleController.isAnimating) return;

    _gestureActive = true;
    _dragOffset.value = 0;
    setState(() {
      _dragging = true;
    });
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (!_gestureActive || !_dragging || _width <= 0) return;

    final position = widget.controller.index - _dragOffset.value / _width;
    // 端のタブをさらに外側へ引っ張らない。
    if (position <= 0 && details.delta.dx > 0) return;
    if (position >= widget.children.length - 1 && details.delta.dx < 0) return;

    _dragOffset.value += details.delta.dx;
  }

  void _handleDragEnd(DragEndDetails details) {
    if (!_gestureActive) return;
    _gestureActive = false;
    if (!_dragging) return;

    final controller = widget.controller;
    final velocity = details.primaryVelocity ?? 0;
    final dragOffset = _dragOffset.value;

    var targetIndex = controller.index;
    if (_width > 0 && dragOffset != 0) {
      final movedLeft = dragOffset < 0;
      final switchedEnough = dragOffset.abs() > _width * _switchDistanceRatio;
      final fastEnough =
          movedLeft ? velocity < -_switchVelocity : velocity > _switchVelocity;
      if (switchedEnough || fastEnough) {
        targetIndex += movedLeft ? 1 : -1;
      }
    }
    targetIndex = targetIndex.clamp(0, widget.children.length - 1).toInt();

    setState(() {
      _dragging = false;
      _settleStartOffset = dragOffset;
    });
    if (targetIndex != controller.index) {
      // 通常モードのタブ切り替えと同じアニメーションで移動する。
      controller.animateTo(targetIndex);
    }
    _settleController.forward(from: 0);
  }

  void _handleDragCancel() {
    if (!_gestureActive) return;
    _gestureActive = false;
    if (!_dragging) return;

    setState(() {
      _dragging = false;
      _settleStartOffset = _dragOffset.value;
    });
    _settleController.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _width = constraints.maxWidth;
        final animation = widget.controller.animation;
        // アニメーションが無い場合は従来どおりの即時切り替えにフォールバックする。
        final Widget content;
        if (animation == null) {
          content = IndexedStack(
            index: widget.controller.index,
            sizing: StackFit.expand,
            children: widget.children,
          );
        } else {
          content = AnimatedBuilder(
            animation: Listenable.merge([
              animation,
              _settleController,
              _dragOffset,
            ]),
            builder: (context, _) {
              final dragFraction =
                  _width > 0 ? _effectiveDragOffset / _width : 0.0;
              final position = animation.value - dragFraction;
              return Stack(
                fit: StackFit.expand,
                children: [
                  for (var i = 0; i < widget.children.length; i++)
                    Positioned.fill(
                      child: Transform.translate(
                        // 現在位置より右のタブは右側から、左のタブは左側から入る。
                        offset: Offset((i - position) * _width, 0),
                        // 画面外のタブはレイアウトを保ったまま描画だけを止める。
                        // 全タブを毎フレーム描画・再構築するとスワイプが重く
                        // なるため、表示範囲に入っているタブだけを描画する。
                        // opacity 0 では子を描画しないうえ、状態とレイアウトは
                        // 維持されるので、タブをまたぐドラッグでもドラッグ元の
                        // 一覧は破棄されない。
                        child: Opacity(
                          opacity: (i - position).abs() < 1.0 ? 1.0 : 0.0,
                          child: RepaintBoundary(
                            child: widget.children[i],
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          );
        }

        return ClipRect(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragStart:
                widget.swipeEnabled ? _handleDragStart : null,
            onHorizontalDragUpdate:
                widget.swipeEnabled ? _handleDragUpdate : null,
            onHorizontalDragEnd: widget.swipeEnabled ? _handleDragEnd : null,
            onHorizontalDragCancel:
                widget.swipeEnabled ? _handleDragCancel : null,
            child: content,
          ),
        );
      },
    );
  }
}
