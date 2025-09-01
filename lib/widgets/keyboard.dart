import 'package:flutter/material.dart';
import '../game/models.dart';

typedef KeyTap = void Function();
typedef LetterTap = void Function(String);

class OnScreenKeyboard extends StatelessWidget {
  final Map<String, TileStatus> letterStates;
  final LetterTap onLetter;
  final KeyTap onEnter;
  final KeyTap onDelete;
  final bool colorBlind;

  const OnScreenKeyboard({
    super.key,
    required this.letterStates,
    required this.onLetter,
    required this.onEnter,
    required this.onDelete,
    this.colorBlind = false,
  });

  static const _rows = ['QWERTYUIOP', 'ASDFGHJKL', 'ZXCVBNM'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final width = MediaQuery.of(context).size.width;
    final isCompact = width < 360;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int r = 0; r < _rows.length; r++)
          Padding(
            padding: EdgeInsets.only(top: r == 0 ? 0 : 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (r == 2)
                  _Key(
                    label: isCompact ? null : 'ENTER',
                    icon: isCompact ? Icons.keyboard_return : null,
                    flex: 13,
                    color: theme.colorScheme.surfaceContainerHighest,
                    onTap: onEnter,
                  ),
                ..._rows[r].split('').map((ch) {
                  final status = letterStates[ch];
                  final color = _statusColor(status, theme);
                  return _Key(
                    label: ch,
                    color: color,
                    onTap: () => onLetter(ch),
                    onLongPressAt: (pos) {
                      final variants = _variantsFor(ch);
                      if (variants.isEmpty) return;
                      final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
                      final rect = RelativeRect.fromLTRB(
                        pos.dx,
                        pos.dy,
                        overlay == null ? 0 : overlay.size.width - pos.dx,
                        overlay == null ? 0 : overlay.size.height - pos.dy,
                      );
                      showMenu<String>(
                        context: context,
                        position: rect,
                        items: variants
                            .map((v) => PopupMenuItem<String>(value: v, child: Text(v)))
                            .toList(),
                      ).then((v) {
                        if (v != null) onLetter(v);
                      });
                    },
                  );
                }),
                if (r == 2)
                  _Key(
                    icon: Icons.backspace_outlined,
                    flex: 13,
                    color: theme.colorScheme.surfaceContainerHighest,
                    onTap: onDelete,
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Color _statusColor(TileStatus? s, ThemeData theme) {
    if (s == null) return theme.colorScheme.surfaceContainerHighest;
    switch (s) {
      case TileStatus.correct:
        return colorBlind ? const Color(0xFFF5793A) : const Color(0xFF6AAA64);
      case TileStatus.present:
        return colorBlind ? const Color(0xFF85C0F9) : const Color(0xFFC9B458);
      case TileStatus.absent:
        return const Color(0xFF787C7E);
      case TileStatus.empty:
        return theme.colorScheme.surfaceContainerHighest;
    }
  }

  List<String> _variantsFor(String base) {
    switch (base) {
      case 'A':
        return ['Á', 'À', 'Â', 'Ã', 'Ä'];
      case 'C':
        return ['Ç'];
      case 'E':
        return ['É', 'È', 'Ê', 'Ë'];
      case 'I':
        return ['Í', 'Ì', 'Î', 'Ï'];
      case 'N':
        return ['Ñ'];
      case 'O':
        return ['Ó', 'Ò', 'Ô', 'Õ', 'Ö'];
      case 'U':
        return ['Ú', 'Ù', 'Û', 'Ü'];
      default:
        return const [];
    }
  }
}

class _Key extends StatefulWidget {
  final String? label;
  final IconData? icon;
  final VoidCallback onTap;
  final Color color;
  final int flex;
  final void Function(Offset globalPosition)? onLongPressAt;
  const _Key({
    required this.onTap,
    required this.color,
    this.label,
    this.icon,
    this.flex = 10,
    this.onLongPressAt,
  });

  @override
  State<_Key> createState() => _KeyState();
}

class _KeyState extends State<_Key> with SingleTickerProviderStateMixin {
  late final AnimationController _pressCtrl;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _pressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 70),
    );
    _scale = Tween<double>(
      begin: 1,
      end: 0.9,
    ).animate(CurvedAnimation(parent: _pressCtrl, curve: Curves.easeOutCubic));
  }

  @override
  void dispose() {
    _pressCtrl.dispose();
    super.dispose();
  }

  void _tap() async {
    await _pressCtrl.forward();
    await _pressCtrl.reverse();
    // haptic for snappier feel
    // ignore: deprecated_member_use
    Feedback.forTap(context);
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final child = AnimatedContainer(
      height: 48,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: widget.color,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Center(
        child: widget.icon != null
            ? Icon(widget.icon, color: Colors.white)
            : Text(
                widget.label ?? '',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
    );

    return Flexible(
      flex: widget.flex,
      child: GestureDetector(
        onTap: _tap,
        onLongPressStart: widget.onLongPressAt == null
            ? null
            : (details) {
                widget.onLongPressAt!(details.globalPosition);
              },
        child: ScaleTransition(scale: _scale, child: child),
      ),
    );
  }
}
