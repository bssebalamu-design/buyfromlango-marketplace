import 'package:flutter/material.dart';

import '../utils/constants.dart';

class ScrollEdgeButtons extends StatefulWidget {
  const ScrollEdgeButtons({
    super.key,
    required this.controller,
    required this.child,
    this.reverse = false,
    this.bottomOffset = 96,
  }) : builder = null;

  const ScrollEdgeButtons.builder({
    super.key,
    required this.builder,
    this.reverse = false,
    this.bottomOffset = 96,
  }) : controller = null,
       child = null;

  final ScrollController? controller;
  final Widget? child;
  final Widget Function(ScrollController controller)? builder;
  final bool reverse;
  final double bottomOffset;

  @override
  State<ScrollEdgeButtons> createState() => _ScrollEdgeButtonsState();
}

class _ScrollEdgeButtonsState extends State<ScrollEdgeButtons> {
  ScrollController? _ownedController;
  final Object _topHeroTag = Object();
  final Object _bottomHeroTag = Object();
  bool _canScroll = false;
  bool _atTop = true;
  bool _atBottom = true;

  ScrollController get _controller => widget.controller ?? _ownedController!;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) _ownedController = ScrollController();
    _controller.addListener(_updatePosition);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updatePosition());
  }

  @override
  void didUpdateWidget(covariant ScrollEdgeButtons oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller) return;
    final ScrollController oldController =
        oldWidget.controller ?? _ownedController!;
    oldController.removeListener(_updatePosition);
    if (oldWidget.controller == null) _ownedController?.dispose();
    _ownedController = widget.controller == null ? ScrollController() : null;
    _controller.addListener(_updatePosition);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updatePosition());
  }

  @override
  void dispose() {
    _controller.removeListener(_updatePosition);
    _ownedController?.dispose();
    super.dispose();
  }

  void _updatePosition() {
    if (!mounted || !_controller.hasClients) return;
    final ScrollPosition position = _controller.position;
    final double top = widget.reverse
        ? position.maxScrollExtent
        : position.minScrollExtent;
    final double bottom = widget.reverse
        ? position.minScrollExtent
        : position.maxScrollExtent;
    final bool canScroll = position.maxScrollExtent > position.minScrollExtent;
    final bool atTop = (position.pixels - top).abs() < 2;
    final bool atBottom = (position.pixels - bottom).abs() < 2;
    if (canScroll != _canScroll || atTop != _atTop || atBottom != _atBottom) {
      setState(() {
        _canScroll = canScroll;
        _atTop = atTop;
        _atBottom = atBottom;
      });
    }
  }

  Future<void> _scrollTo({required bool top}) async {
    if (!_controller.hasClients) return;
    final ScrollPosition position = _controller.position;
    final double target = top
        ? (widget.reverse ? position.maxScrollExtent : position.minScrollExtent)
        : (widget.reverse ? position.minScrollExtent : position.maxScrollExtent);
    await _controller.animateTo(
      target,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final Widget scrollChild =
        widget.builder?.call(_controller) ?? widget.child!;
    return Stack(
      fit: StackFit.expand,
      children: [
        scrollChild,
        if (_canScroll)
          Positioned(
            right: 12,
            bottom: widget.bottomOffset,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FloatingActionButton.small(
                  heroTag: _topHeroTag,
                  tooltip: 'Back to top',
                  onPressed: _atTop ? null : () => _scrollTo(top: true),
                  backgroundColor: AppColors.deepForestGreen,
                  foregroundColor: AppColors.harvestYellow,
                  child: const Icon(Icons.keyboard_arrow_up),
                ),
                const SizedBox(height: 8),
                FloatingActionButton.small(
                  heroTag: _bottomHeroTag,
                  tooltip: 'Back to bottom',
                  onPressed: _atBottom ? null : () => _scrollTo(top: false),
                  backgroundColor: AppColors.deepForestGreen,
                  foregroundColor: AppColors.harvestYellow,
                  child: const Icon(Icons.keyboard_arrow_down),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
