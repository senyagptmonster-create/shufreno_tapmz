import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/brand.dart';
import '../app/store.dart';
import '../app/theme.dart';

/// Water tracker. The glass fills the screen and rises as you drink — the
/// whole interface is one level indicator, nothing else competes with it.
class ProductApp extends StatefulWidget {
  const ProductApp({super.key});

  @override
  State<ProductApp> createState() => _ProductAppState();
}

class _ProductAppState extends State<ProductApp>
    with SingleTickerProviderStateMixin {
  static const _kToday = 'hy_today';
  static const _kDay = 'hy_day';
  static const _kGoal = 'hy_goal';
  static const _kStreak = 'hy_streak';
  static const _kBest = 'hy_best';
  static const _portions = <int>[150, 250, 350, 500];

  int _today = 0;
  int _goal = 2000;
  int _streak = 0;
  int _best = 0;
  int _portion = 250;
  bool _ready = false;

  late final AnimationController _wave;

  @override
  void initState() {
    super.initState();
    _wave = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
    _restore();
  }

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  /// Локальная дата как число: сравнение по дню без возни с часовыми поясами.
  int get _todayStamp {
    final now = DateTime.now();
    return now.year * 10000 + now.month * 100 + now.day;
  }

  Future<void> _restore() async {
    final storedDay = await Store.getInt(_kDay);
    final goal = await Store.getInt(_kGoal, fallback: 2000);
    final streak = await Store.getInt(_kStreak);
    final best = await Store.getInt(_kBest);
    var today = await Store.getInt(_kToday);

    // Новый день — счётчик обнуляем, но серию сохраняем
    if (storedDay != _todayStamp) {
      today = 0;
      await Store.setInt(_kToday, 0);
      await Store.setInt(_kDay, _todayStamp);
    }

    if (!mounted) return;
    setState(() {
      _today = today;
      _goal = goal.clamp(500, 5000);
      _streak = streak;
      _best = best;
      _ready = true;
    });
  }

  Future<void> _add(int ml) async {
    final was = _today >= _goal;
    final next = math.max(0, _today + ml);
    setState(() => _today = next);
    HapticFeedback.lightImpact();

    await Store.setInt(_kToday, next);
    await Store.setInt(_kDay, _todayStamp);

    // Серия засчитывается один раз за день, в момент достижения цели
    if (!was && next >= _goal) {
      final streak = _streak + 1;
      final best = math.max(_best, streak);
      await Store.setInt(_kStreak, streak);
      await Store.setInt(_kBest, best);
      if (!mounted) return;
      setState(() {
        _streak = streak;
        _best = best;
      });
      HapticFeedback.mediumImpact();
    }
  }

  Future<void> _setGoal(int goal) async {
    setState(() => _goal = goal.clamp(500, 5000));
    await Store.setInt(_kGoal, _goal);
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return Scaffold(
        backgroundColor: cBg,
        body: Center(child: CircularProgressIndicator(color: cAccent)),
      );
    }

    final fill = (_today / _goal).clamp(0.0, 1.0);
    final reached = _today >= _goal;

    return Scaffold(
      backgroundColor: cBg,
      body: SafeArea(
        child: Column(
          children: [
            _header(),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _add(_portion),
                onLongPress: () => _add(-_portion),
                child: AnimatedBuilder(
                  animation: _wave,
                  builder: (context, child) => CustomPaint(
                    painter: _GlassPainter(
                      fill: fill,
                      phase: _wave.value,
                      water: cAlt,
                      glass: AppTheme.border,
                    ),
                    child: child,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$_today',
                          style: TextStyle(
                            fontFamily: kDisplayFont,
                            fontSize: 76,
                            height: 1.0,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Text(
                          'of $_goal ml',
                          style: AppTheme.text(
                            15,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          reached ? 'GOAL REACHED' : 'TAP TO DRINK',
                          style: AppTheme.text(
                            12,
                            color: reached ? cCorrect : cAlt,
                            weight: FontWeight.w700,
                            spacing: 2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            _portionRow(),
            _stats(),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 12, 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              kProductTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.display(24),
            ),
          ),
          IconButton(
            onPressed: () => _setGoal(_goal - 250),
            icon: const Icon(Icons.remove_circle_outline_rounded),
            color: AppTheme.textMuted,
            tooltip: 'Lower the goal',
          ),
          IconButton(
            onPressed: () => _setGoal(_goal + 250),
            icon: const Icon(Icons.add_circle_outline_rounded),
            color: cAlt,
            tooltip: 'Raise the goal',
          ),
        ],
      ),
    );
  }

  Widget _portionRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          for (final p in _portions) ...[
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _portion = p),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: AppTheme.radiusOf(0.7),
                    color: p == _portion
                        ? cAlt.withValues(alpha: 0.18)
                        : Colors.transparent,
                    border: Border.all(
                      color: p == _portion ? cAlt : AppTheme.border,
                      width: p == _portion ? 1.6 : 1.1,
                    ),
                  ),
                  child: Text(
                    '$p',
                    style: AppTheme.text(
                      14,
                      weight: FontWeight.w700,
                      color: p == _portion ? cAlt : AppTheme.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
            if (p != _portions.last) const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  Widget _stats() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: AppTheme.border)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _stat('STREAK', '$_streak'),
          _stat('BEST', '$_best'),
          _stat('PORTION', '$_portion'),
        ],
      ),
    );
  }

  Widget _stat(String label, String value) {
    return Flexible(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontFamily: kDisplayFont,
                fontSize: 22,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.text(10, color: AppTheme.textMuted, spacing: 1.4),
          ),
        ],
      ),
    );
  }
}

class _GlassPainter extends CustomPainter {
  final double fill;
  final double phase;
  final Color water;
  final Color glass;

  const _GlassPainter({
    required this.fill,
    required this.phase,
    required this.water,
    required this.glass,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final level = size.height * (1 - fill);
    final path = Path()..moveTo(0, level);

    // Две синусоиды в противофазе дают живую поверхность вместо ровной линии
    const amplitude = 10.0;
    for (var x = 0.0; x <= size.width; x += 4) {
      final t = x / size.width;
      final y = level +
          math.sin((t * 2 * math.pi) + phase * 2 * math.pi) * amplitude +
          math.sin((t * 4 * math.pi) - phase * 2 * math.pi) * amplitude * 0.4;
      path.lineTo(x, y);
    }
    path
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(path, Paint()..color = water.withValues(alpha: 0.22));

    final surface = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = water;
    canvas.drawPath(path, surface);

    // Разметка по четвертям
    final tick = Paint()
      ..color = glass
      ..strokeWidth = 1;
    for (var i = 1; i < 4; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width * 0.05, y), tick);
      canvas.drawLine(
        Offset(size.width * 0.95, y),
        Offset(size.width, y),
        tick,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _GlassPainter old) =>
      old.fill != fill ||
      old.phase != phase ||
      old.water != water ||
      old.glass != glass;
}
