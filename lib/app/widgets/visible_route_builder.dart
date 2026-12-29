import 'package:flutter/widgets.dart';

/// Like [ListenableBuilder], but skips rebuilds while its route is covered by
/// another route in the [Navigator] stack (adapted from `jaga_komplek`).
///
/// When the covered route becomes current again (for example after a pop),
/// Flutter's [ModalRoute.isCurrentOf] dependency triggers one fresh rebuild.
class VisibleRouteBuilder extends StatefulWidget {
  const VisibleRouteBuilder({
    super.key,
    required this.listenable,
    required this.builder,
  });

  final Listenable listenable;
  final WidgetBuilder builder;

  @override
  State<VisibleRouteBuilder> createState() => _VisibleRouteBuilderState();
}

class _VisibleRouteBuilderState extends State<VisibleRouteBuilder> {
  bool _isCurrent = true;

  @override
  void initState() {
    super.initState();
    widget.listenable.addListener(_onChanged);
  }

  @override
  void didUpdateWidget(VisibleRouteBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.listenable != widget.listenable) {
      oldWidget.listenable.removeListener(_onChanged);
      widget.listenable.addListener(_onChanged);
    }
  }

  @override
  void dispose() {
    widget.listenable.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (_isCurrent && mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    _isCurrent = ModalRoute.isCurrentOf(context) ?? true;
    return widget.builder(context);
  }
}
