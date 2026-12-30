import 'package:flutter/material.dart';
import 'package:kifdamari/snackbars/app_snackbar_card.dart';

class ShowSuccessSnackbar {
  static void show(BuildContext context, String message) {
    final overlayState = Overlay.of(context);
    late OverlayEntry overlayEntry;

    overlayEntry = OverlayEntry(
      builder: (context) => SuccessSnackBarWidget(
        message: message,
        onDismissed: () {
          if (overlayEntry.mounted) {
            overlayEntry.remove();
          }
        },
      ),
    );

    overlayState.insert(overlayEntry);
  }
}

class SuccessSnackBarWidget extends StatefulWidget {
  final String message;
  final VoidCallback onDismissed;

  const SuccessSnackBarWidget({
    super.key,
    required this.message,
    required this.onDismissed,
  });

  @override
  State<SuccessSnackBarWidget> createState() => _SuccessSnackBarWidgetState();
}

class _SuccessSnackBarWidgetState extends State<SuccessSnackBarWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _opacityAnimation;
  bool _isDismissed = false;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );

    _opacityAnimation = Tween<double>(
      begin: 1.0,
      end: 0.0,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOut,
    ));

    _startLifecycle();
  }

  Future<void> _startLifecycle() async {
    await Future.delayed(const Duration(seconds: 2));
    if (!mounted || _isDismissed) return;
    
    await _controller.forward();    
    _dismiss();
  }

  void _dismiss() {
    if (_isDismissed) return;
    _isDismissed = true;
    widget.onDismissed();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return Positioned(
      bottom: bottomPadding + 24,
      left: 0,
      right: 0,
      child: Center(
        child: Dismissible(
          key: UniqueKey(),
          direction: DismissDirection.down,
          onDismissed: (direction) {
            _dismiss();
          },
          child: FadeTransition(
            opacity: _opacityAnimation,
            child: Material(
              color: Colors.transparent,
              child: AppSnackBarCard(
                icon: Icons.check,
                iconColor: AppSnackBarCard.successIconColor,
                message: widget.message,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
