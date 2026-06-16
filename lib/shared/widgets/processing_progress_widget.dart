import 'package:flutter/material.dart';

class ProcessingProgressWidget extends StatefulWidget {
  final double completedProgress;
  final int totalItems;
  final String statusText;

  const ProcessingProgressWidget({
    super.key,
    required this.completedProgress,
    required this.totalItems,
    required this.statusText,
  });

  @override
  State<ProcessingProgressWidget> createState() =>
      _ProcessingProgressWidgetState();
}

class _ProcessingProgressWidgetState extends State<ProcessingProgressWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
    _animation = AlwaysStoppedAnimation(widget.completedProgress);
    _startSimulation();
  }

  void _startSimulation() {
    double base = widget.completedProgress;
    if (base >= 1.0) {
      _controller.stop();
      return;
    }
    double chunk = widget.totalItems > 0 ? 1.0 / widget.totalItems : 1.0;
    double target = base + (chunk * 0.8); // 80% ceiling per item

    _animation = Tween<double>(
      begin: base,
      end: target,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

    _controller.forward(from: 0.0);
  }

  @override
  void didUpdateWidget(ProcessingProgressWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.completedProgress != oldWidget.completedProgress) {
      if (widget.completedProgress >= 1.0) {
        _controller.stop();
      } else {
        _startSimulation();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        double currentVal = widget.completedProgress >= 1.0
            ? 1.0
            : _animation.value;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              label:
                  'Processing status: ${widget.statusText}, progress: ${(currentVal * 100).toStringAsFixed(0)} percent',
              value: '${(currentVal * 100).toStringAsFixed(0)}%',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    widget.statusText,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(value: currentVal),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${(currentVal * 100).toStringAsFixed(0)}%',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        );
      },
    );
  }
}
