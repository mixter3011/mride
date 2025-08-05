import 'package:flutter/material.dart';
import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';

class AnimatedSnackBar {
  static void show({
    required BuildContext context,
    required String title,
    required String message,
    required ContentType contentType,
  }) {
    final overlay = Overlay.of(context);
    late OverlayEntry overlayEntry;

    overlayEntry = OverlayEntry(
      builder: (context) => _AnimatedSnackBarWidget(
        title: title,
        message: message,
        contentType: contentType,
        onDismiss: () => overlayEntry.remove(),
      ),
    );

    overlay.insert(overlayEntry);

    Future.delayed(const Duration(seconds: 4), () {
      if (overlayEntry.mounted) overlayEntry.remove();
    });
  }
}

class _AnimatedSnackBarWidget extends StatefulWidget {
  final String title;
  final String message;
  final ContentType contentType;
  final VoidCallback onDismiss;

  const _AnimatedSnackBarWidget({
    required this.title,
    required this.message,
    required this.contentType,
    required this.onDismiss,
  });

  @override
  State<_AnimatedSnackBarWidget> createState() =>
      _AnimatedSnackBarWidgetState();
}

class _AnimatedSnackBarWidgetState extends State<_AnimatedSnackBarWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -1),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 10,
      left: 16,
      right: 16,
      child: SlideTransition(
        position: _slideAnimation,
        child: Material(
          color: Colors.transparent,
          child: AwesomeSnackbarContent(
            title: widget.title,
            message: widget.message,
            contentType: widget.contentType,
          ),
        ),
      ),
    );
  }
}
