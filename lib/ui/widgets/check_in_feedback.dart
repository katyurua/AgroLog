import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../providers/agro_provider.dart';

class TopMiniPillManager {
  TopMiniPillManager._();
  static OverlayEntry? _currentEntry;
  static Timer? _timer;

  static void show(BuildContext context, String message) {
    _timer?.cancel();
    _currentEntry?.remove();
    _currentEntry = null;

    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    final entry = OverlayEntry(
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return Positioned(
          top: MediaQuery.of(ctx).padding.top + 52,
          left: 16,
          right: 16,
          child: IgnorePointer(
            child: Center(
              child: Material(
                color: Colors.transparent,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: cs.inverseSurface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: cs.outlineVariant),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black26,
                        blurRadius: 6,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Text(
                    message,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: cs.onInverseSurface,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

    _currentEntry = entry;
    overlay.insert(entry);
    _timer = Timer(const Duration(milliseconds: 1100), () {
      _currentEntry?.remove();
      _currentEntry = null;
    });
  }
}

class CheckInButton extends StatefulWidget {
  final bool enabled;
  final String feedbackLabel;
  final Future<void> Function() onPressed;

  const CheckInButton({
    super.key,
    required this.enabled,
    required this.feedbackLabel,
    required this.onPressed,
  });

  @override
  State<CheckInButton> createState() => _CheckInButtonState();
}

class _CheckInButtonState extends State<CheckInButton> {
  bool _justCheckedIn = false;
  Timer? _resetTimer;

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  Future<void> _handleTap() async {
    await widget.onPressed();
    await HapticFeedback.lightImpact();
    if (!mounted) return;

    final mode = context.read<AgroProvider>().checkInFeedbackMode;
    if (mode == 'inline') {
      _resetTimer?.cancel();
      setState(() => _justCheckedIn = true);
      _resetTimer = Timer(const Duration(milliseconds: 1000), () {
        if (mounted) setState(() => _justCheckedIn = false);
      });
    } else {
      TopMiniPillManager.show(context, '✓ ${widget.feedbackLabel}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return FilledButton.tonal(
      onPressed: widget.enabled ? _handleTap : null,
      child: Text(_justCheckedIn ? '✓ 已打卡' : '打卡'),
    );
  }
}
