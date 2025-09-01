import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:confetti/confetti.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/daily_picker.dart';
import '../game/evaluator.dart';
import '../game/models.dart';
import '../game/words_loader.dart';
import '../widgets/keyboard.dart';

class GamePage extends StatefulWidget {
  const GamePage({super.key});

  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> with TickerProviderStateMixin {
  final _langs = const ['en', 'es', 'fr', 'mg'];
  String _lang = 'en';
  static const _wordLength = 5;
  static const _maxAttempts = 6;

  WordBank? _bank;
  String? _answer;

  final List<String> _guesses = [];
  final List<List<TileStatus>> _boards = [];
  String _current = '';

  final _controller = TextEditingController();
  final _focus = FocusNode();
  bool _isRevealing = false;
  bool _isWin = false;
  bool _gameOver = false;
  final FocusNode _rawFocus = FocusNode();
  late final ConfettiController _confetti;
  int _shakeToken = 0;
  // Stats + preferences (persisted)
  int _gamesPlayed = 0;
  int _wins = 0;
  int _currentStreak = 0;
  int _bestStreak = 0;
  bool _colorBlind = false;
  bool _hardMode = false;

  @override
  void initState() {
    super.initState();
    _confetti = ConfettiController(
      duration: const Duration(milliseconds: 1400),
    );
    _loadBank();
    _loadPrefs();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    _rawFocus.dispose();
    _confetti.dispose();
    super.dispose();
  }

  Future<void> _loadBank({bool random = false}) async {
    final bank = await WordsLoader.load(_lang);
    setState(() => _bank = bank);
    _pickAnswer(random: random);
  }

  void _pickAnswer({bool random = false}) {
    if (_bank == null || _bank!.words.isEmpty) return;
    int idx;
    if (random) {
      final rnd = Random();
      idx = rnd.nextInt(_bank!.words.length);
      if (_answer != null && _bank!.words.length > 1) {
        for (int i = 0; i < 5 && _bank!.words[idx] == _answer; i++) {
          idx = rnd.nextInt(_bank!.words.length);
        }
      }
    } else {
      idx = dailyIndex(
        date: DateTime.now(),
        listLength: _bank!.words.length,
        lang: _lang,
      );
    }
    setState(() {
      _confetti.stop();
      _answer = _bank!.words[idx].toUpperCase();
      _guesses.clear();
      _boards.clear();
      _controller.clear();
      _current = '';
      _isWin = false;
      _gameOver = false;
    });
  }

  Color _statusColor(TileStatus s, ThemeData theme) {
    switch (s) {
      case TileStatus.correct:
        return _colorBlind ? const Color(0xFFF5793A) : const Color(0xFF6AAA64);
      case TileStatus.present:
        return _colorBlind ? const Color(0xFF85C0F9) : const Color(0xFFC9B458);
      case TileStatus.absent:
        return const Color(0xFF787C7E);
      case TileStatus.empty:
        return Colors.transparent;
    }
  }

  Future<void> _submit() async {
    if (_isRevealing || _gameOver) return;
    final guess = _current.trim().toUpperCase();
    if (guess.length != _wordLength) return;
    if (_hardMode) {
      final reason = _violatesHardMode(guess);
      if (reason != null) {
        _shakeRow();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(reason)));
        return;
      }
    }
    if (_bank == null || !_bank!.words.contains(guess)) {
      _shakeRow();
      return;
    }
    if (_answer == null) return;

    setState(() {
      _guesses.add(guess);
      _boards.add(List.filled(_wordLength, TileStatus.empty));
      _controller.clear();
      _current = '';
    });

    _isRevealing = true;
    final res = evaluateGuess(_answer!, guess);
    for (int i = 0; i < res.statuses.length; i++) {
      await Future.delayed(const Duration(milliseconds: 140));
      setState(() {
        _boards.last[i] = res.statuses[i];
      });
    }
    _isRevealing = false;

    if (res.isWin) {
      setState(() {
        _isWin = true;
        _gameOver = true;
        _gamesPlayed++;
        _wins++;
        _currentStreak++;
        if (_currentStreak > _bestStreak) _bestStreak = _currentStreak;
      });
      _confetti.play();
      _savePrefs();
      if (mounted) _showWinSheet();
    } else if (_guesses.length >= _maxAttempts) {
      // Out of attempts: reveal answer, then auto-reset
      setState(() {
        _gameOver = true;
        _gamesPlayed++;
        _currentStreak = 0;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Answer: ${_answer ?? ''}')));
      _savePrefs();
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) _pickAnswer(random: true);
      });
    }
  }

  void _shakeRow() {
    setState(() => _shakeToken++);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mots'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            onPressed: _openSettings,
            icon: const Icon(Icons.tune),
          ),
          IconButton(
            tooltip: 'How to play',
            onPressed: () => showDialog(
              context: context,
              builder: (context) => const _HowToPlayDialog(),
            ),
            icon: const Icon(Icons.help_outline),
          ),
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _lang,
              onChanged: (v) async {
                if (v == null) return;
                setState(() => _lang = v);
                await _loadBank(random: true);
              },
              items: _langs
                  .map(
                    (l) => DropdownMenuItem<String>(
                      value: l,
                      child: Text(l.toUpperCase()),
                    ),
                  )
                  .toList(),
            ),
          ),
          IconButton(
            tooltip: 'New word',
            onPressed: () => _pickAnswer(random: true),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _bank == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: RawKeyboardListener(
                focusNode: _rawFocus,
                autofocus: true,
                onKey: (evt) {
                  if (evt is! RawKeyDownEvent || evt.repeat) return;
                  if (evt.logicalKey == LogicalKeyboardKey.backspace) {
                    _delete();
                  } else if (evt.logicalKey == LogicalKeyboardKey.enter) {
                    _submit();
                  } else {
                    final label = evt.character ?? evt.logicalKey.keyLabel;
                    if (RegExp(r'^[A-Za-zÀ-ÖØ-öø-ÿ]$').hasMatch(label)) {
                      _type(label.toUpperCase());
                    }
                  }
                },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const SizedBox(height: 6),
                    Stack(
                      alignment: Alignment.topCenter,
                      children: [
                        _Board(
                          wordLength: _wordLength,
                          maxAttempts: _maxAttempts,
                          guesses: _guesses,
                          current: _current,
                          boards: _boards,
                          colorFor: (s) => _statusColor(s, theme),
                          shakeToken: _shakeToken,
                        ),
                        Align(
                          alignment: Alignment.topCenter,
                          child: ConfettiWidget(
                            confettiController: _confetti,
                            blastDirectionality: BlastDirectionality.explosive,
                            colors: const [
                              Color(0xFF6AAA64),
                              Color(0xFFC9B458),
                              Color(0xFF787C7E),
                            ],
                            emissionFrequency: 0.05,
                            numberOfParticles: 16,
                            maxBlastForce: 15,
                            minBlastForce: 5,
                            gravity: 0.25,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    OnScreenKeyboard(
                      letterStates: _letterStates(),
                      colorBlind: _colorBlind,
                      onLetter: _type,
                      onEnter: _submit,
                      onDelete: _delete,
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  void _type(String ch) {
    if (_isRevealing || _gameOver) return;
    if (_current.length >= _wordLength) return;
    setState(() => _current += ch);
  }

  void _delete() {
    if (_isRevealing || _gameOver) return;
    if (_current.isEmpty) return;
    setState(() => _current = _current.substring(0, _current.length - 1));
  }

  Map<String, TileStatus> _letterStates() {
    final map = <String, TileStatus>{};
    int rank(TileStatus s) {
      switch (s) {
        case TileStatus.absent:
          return 0;
        case TileStatus.present:
          return 1;
        case TileStatus.correct:
          return 2;
        default:
          return -1;
      }
    }

    for (int r = 0; r < _boards.length; r++) {
      final guess = _guesses[r];
      final statuses = _boards[r];
      for (int i = 0; i < statuses.length; i++) {
        final ch = guess[i];
        final st = statuses[i];
        final prev = map[ch];
        if (prev == null || rank(st) > rank(prev)) {
          map[ch] = st;
        }
      }
    }
    return map;
  }

  String? _violatesHardMode(String guess) {
    // Enforce greens fixed in place and all yellow/green letters included
    final needCounts = <String, int>{};
    for (int r = 0; r < _boards.length; r++) {
      final g = _guesses[r];
      final st = _boards[r];
      for (int i = 0; i < st.length; i++) {
        final ch = g[i];
        if (st[i] == TileStatus.correct) {
          if (guess[i] != ch) {
            return 'Hard mode: keep $ch at position ${i + 1}';
          }
          needCounts[ch] = (needCounts[ch] ?? 0) + 1;
        } else if (st[i] == TileStatus.present) {
          needCounts[ch] = (needCounts[ch] ?? 0) + 1;
        }
      }
    }
    if (needCounts.isEmpty) return null;
    final guessCounts = <String, int>{};
    for (final ch in guess.split('')) {
      guessCounts[ch] = (guessCounts[ch] ?? 0) + 1;
    }
    for (final e in needCounts.entries) {
      if ((guessCounts[e.key] ?? 0) < e.value) {
        return 'Hard mode: include ${e.key} at least ${e.value}×';
      }
    }
    return null;
  }

  // --- Win Sheet & Sharing ---
  void _showWinSheet() {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      backgroundColor: theme.colorScheme.surfaceContainer,
      builder: (context) {
        final attempts = _guesses.length;
        final played = _gamesPlayed;
        final wins = _wins;
        final winPct = played == 0 ? 0 : ((wins / played) * 100).round();
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Nice! You solved it in $attempts/$_maxAttempts',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              if (_answer != null)
                Text(
                  'Word: ${_answer!}',
                  style: TextStyle(
                    color: theme.colorScheme.onSurface.withOpacity(0.8),
                  ),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _copyShare,
                      icon: const Icon(Icons.share),
                      label: const Text('Copy Result'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).maybePop();
                      _pickAnswer(random: true);
                    },
                    icon: const Icon(Icons.refresh),
                    label: const Text('Play again'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildStat(context, 'Played', '$played'),
                  _buildStat(context, 'Win %', '$winPct'),
                  _buildStat(context, 'Streak', '$_currentStreak'),
                  _buildStat(context, 'Best', '$_bestStreak'),
                ],
              ),
              // Fill values using Inherited? Simpler: build inline
            ],
          ),
        );
      },
    );
  }

  void _copyShare() {
    final text = _buildShareText();
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Result copied to clipboard')));
  }

  String _buildShareText() {
    final b = StringBuffer();
    b.writeln('Mots ${_lang.toUpperCase()} ${_guesses.length}/$_maxAttempts');
    for (final row in _boards) {
      final line = row.map(_emojiFor).join();
      b.writeln(line);
    }
    return b.toString().trimRight();
  }

  String _emojiFor(TileStatus s) {
    switch (s) {
      case TileStatus.correct:
        return '🟩';
      case TileStatus.present:
        return '🟨';
      case TileStatus.absent:
        return '⬛';
      case TileStatus.empty:
        return '⬛';
    }
  }

  Widget _buildStat(BuildContext context, String label, String value) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurface.withOpacity(0.7),
          ),
        ),
      ],
    );
  }

  // --- Preferences (persistence) ---
  static const _kPlayed = 'stats.played';
  static const _kWins = 'stats.wins';
  static const _kStreak = 'stats.streak';
  static const _kBest = 'stats.best';
  static const _kColorBlind = 'prefs.color_blind';
  static const _kHard = 'prefs.hard_mode';

  Future<void> _loadPrefs() async {
    try {
      final sp = await SharedPreferences.getInstance();
      setState(() {
        _gamesPlayed = sp.getInt(_kPlayed) ?? 0;
        _wins = sp.getInt(_kWins) ?? 0;
        _currentStreak = sp.getInt(_kStreak) ?? 0;
        _bestStreak = sp.getInt(_kBest) ?? 0;
        _colorBlind = sp.getBool(_kColorBlind) ?? false;
        _hardMode = sp.getBool(_kHard) ?? false;
      });
    } catch (_) {}
  }

  Future<void> _savePrefs() async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setInt(_kPlayed, _gamesPlayed);
      await sp.setInt(_kWins, _wins);
      await sp.setInt(_kStreak, _currentStreak);
      await sp.setInt(_kBest, _bestStreak);
      await sp.setBool(_kColorBlind, _colorBlind);
      await sp.setBool(_kHard, _hardMode);
    } catch (_) {}
  }

  void _openSettings() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheet) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SwitchListTile(
                    value: _colorBlind,
                    title: const Text('High Contrast (Color‑blind)'),
                    onChanged: (v) {
                      setSheet(() => _colorBlind = v);
                      setState(() {});
                      _savePrefs();
                    },
                  ),
                  SwitchListTile(
                    value: _hardMode,
                    title: const Text('Hard Mode'),
                    onChanged: (v) {
                      setSheet(() => _hardMode = v);
                      setState(() {});
                      _savePrefs();
                    },
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _HowToPlayDialog extends StatelessWidget {
  const _HowToPlayDialog();

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('How to play'),
      content: const Text(
        'Guess the 5-letter word in 6 tries.\n\n'
        '- Each guess must be a valid word in the selected language.\n'
        '- The tile flips to show: green (correct), yellow (present), gray (absent).\n'
        '- A new word is available each day per language.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('OK'),
        ),
      ],
    );
  }
}

class _Board extends StatelessWidget {
  final int wordLength;
  final int maxAttempts;
  final List<String> guesses;
  final String current;
  final List<List<TileStatus>> boards;
  final Color Function(TileStatus) colorFor;
  final int shakeToken;
  const _Board({
    required this.wordLength,
    required this.maxAttempts,
    required this.guesses,
    required this.current,
    required this.boards,
    required this.colorFor,
    required this.shakeToken,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final side = min(MediaQuery.of(context).size.width, 420.0);
    return Center(
      child: SizedBox(
        width: side,
        child: Column(
          children: List.generate(maxAttempts, (row) {
            final isCurrent = row == guesses.length;
            final guess = row < guesses.length
                ? guesses[row]
                : (isCurrent ? current : '');
            final statuses = row < boards.length
                ? boards[row]
                : List.filled(wordLength, TileStatus.empty);
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: _Shake(
                play: isCurrent ? shakeToken : -1,
                child: Builder(
                  builder: (context) {
                    final rowWidget = Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(wordLength, (col) {
                        final letter = col < guess.length ? guess[col] : '';
                        final status = statuses[col];
                        final delay = Duration(milliseconds: 220 * col);
                        return _Tile(
                          size: (side - 8 * (wordLength - 1)) / wordLength,
                          letter: letter,
                          status: status,
                          color: colorFor(status),
                          textColor: theme.colorScheme.onPrimary,
                          delay: delay,
                        );
                      }),
                    );
                    return isCurrent
                        ? _FlashBorder(play: shakeToken, child: rowWidget)
                        : rowWidget;
                  },
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

class _Tile extends StatefulWidget {
  final double size;
  final String letter;
  final TileStatus status;
  final Color color;
  final Color textColor;
  final Duration delay;

  const _Tile({
    required this.size,
    required this.letter,
    required this.status,
    required this.color,
    required this.textColor,
    required this.delay,
  });

  @override
  State<_Tile> createState() => _TileState();
}

class _TileState extends State<_Tile> with TickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _flip;
  late final AnimationController _popCtrl;
  late final Animation<double> _pop;
  String _prevLetter = '';

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    _flip = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOutBack));
    _popCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 110),
    );
    _pop = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(
          begin: 1.0,
          end: 1.08,
        ).chain(CurveTween(curve: Curves.easeOut)),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: 1.08,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeIn)),
        weight: 50,
      ),
    ]).animate(_popCtrl);
    // Start delayed so rows reveal in sequence
    Future.delayed(widget.delay, () {
      if (mounted && widget.status != TileStatus.empty) _ctrl.forward();
    });
  }

  @override
  void didUpdateWidget(covariant _Tile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.status == TileStatus.empty &&
        widget.status != TileStatus.empty) {
      Future.delayed(widget.delay, () {
        if (mounted) _ctrl.forward(from: 0);
      });
    }
    if (widget.status == TileStatus.empty &&
        widget.letter != _prevLetter &&
        widget.letter.isNotEmpty) {
      _popCtrl.forward(from: 0);
    }
    _prevLetter = widget.letter;
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _popCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bg = widget.status == TileStatus.empty
        ? Colors.transparent
        : widget.color;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFF3A3A3C)),
        ),
        child: AnimatedBuilder(
          animation: Listenable.merge([_flip, _popCtrl]),
          builder: (context, child) {
            final t = _flip.value;
            final angle = pi * t;
            final isBack = angle > pi / 2;
            return Transform.scale(
              scale: _pop.value,
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0015)
                  ..rotateX(angle),
                child: Container(
                  alignment: Alignment.center,
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.rotationX(isBack ? pi : 0),
                    child: Text(
                      widget.letter,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(
                            color: widget.status == TileStatus.empty
                                ? Theme.of(context).colorScheme.onSurface
                                : widget.textColor,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 2,
                          ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Shake extends StatefulWidget {
  final int play;
  final Widget child;
  const _Shake({required this.play, required this.child});

  @override
  State<_Shake> createState() => _ShakeState();
}

class _ShakeState extends State<_Shake> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _anim;
  int _lastPlay = 0; // ensure no initial shake when play starts at 0

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _anim = CurvedAnimation(parent: _ctrl, curve: Curves.elasticIn);
  }

  @override
  void didUpdateWidget(covariant _Shake oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.play != _lastPlay && widget.play >= 0) {
      _lastPlay = widget.play;
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, child) {
        final t = _anim.value;
        final dx = sin(t * pi * 6) * 8;
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: widget.child,
    );
  }
}

class _FlashBorder extends StatefulWidget {
  final int play;
  final Widget child;
  const _FlashBorder({required this.play, required this.child});

  @override
  State<_FlashBorder> createState() => _FlashBorderState();
}

class _FlashBorderState extends State<_FlashBorder>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );
  late final Animation<double> _t = CurvedAnimation(
    parent: _ctrl,
    curve: Curves.easeOutCubic,
  );
  int _lastPlay = -1;

  @override
  void didUpdateWidget(covariant _FlashBorder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.play != _lastPlay && widget.play >= 0) {
      _lastPlay = widget.play;
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).colorScheme.surfaceContainer;
    return AnimatedBuilder(
      animation: _t,
      builder: (context, child) {
        if (!_ctrl.isAnimating && _ctrl.value == 0) {
          return child!; // no flash until triggered
        }
        final c = Color.lerp(
          base,
          Colors.redAccent,
          (1 - (1 - _t.value) * (1 - _t.value)) * 0.5,
        )!;
        return Container(
          padding: const EdgeInsets.symmetric(vertical: 2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: c, width: 1),
          ),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}
