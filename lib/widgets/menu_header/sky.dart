import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:torn_pda/models/menu_header/celebrations.dart';
import 'package:torn_pda/models/menu_header/sky_motion.dart';
import 'package:torn_pda/widgets/menu_header/awareness_week.dart';
import 'package:torn_pda/widgets/menu_header/black_friday.dart';
import 'package:torn_pda/widgets/menu_header/caffeine_con.dart';
import 'package:torn_pda/widgets/menu_header/christmas_town.dart';
import 'package:torn_pda/widgets/menu_header/easter_egg_hunt.dart';
import 'package:torn_pda/widgets/menu_header/elimination.dart';
import 'package:torn_pda/widgets/menu_header/employee_appreciation_day.dart';
import 'package:torn_pda/widgets/menu_header/four_twenty_day.dart';
import 'package:torn_pda/widgets/menu_header/halloween.dart';
import 'package:torn_pda/widgets/menu_header/international_beer_day.dart';
import 'package:torn_pda/widgets/menu_header/museum_day.dart';
import 'package:torn_pda/widgets/menu_header/sky_painter.dart';
import 'package:torn_pda/widgets/menu_header/sky_parts.dart';
import 'package:torn_pda/widgets/menu_header/slash_wednesday.dart';
import 'package:torn_pda/widgets/menu_header/st_patricks_day.dart';
import 'package:torn_pda/widgets/menu_header/torn_anniversary.dart';
import 'package:torn_pda/widgets/menu_header/tourism_day.dart';
import 'package:torn_pda/widgets/menu_header/valentines_day.dart';
import 'package:torn_pda/widgets/menu_header/weekend_road_trip.dart';
import 'package:torn_pda/widgets/menu_header/world_blood_donor_day.dart';
import 'package:torn_pda/widgets/menu_header/world_diabetes_day.dart';
import 'package:torn_pda/widgets/menu_header/world_population_day.dart';
import 'package:torn_pda/widgets/menu_header/world_tiger_day.dart';

// Celebrations with their own sky
const skyThemes = <TornCelebration, SkyTheme>{
  TornCelebration.awareness: awarenessWeekSky,
  TornCelebration.roadTrip: weekendRoadTripSky,
  TornCelebration.valentine: valentinesDaySky,
  TornCelebration.employee: employeeAppreciationDaySky,
  TornCelebration.stPatrick: stPatricksDaySky,
  TornCelebration.easter: easterEggHuntSky,
  TornCelebration.fourTwenty: fourTwentyDaySky,
  TornCelebration.museum: museumDaySky,
  TornCelebration.bloodDonor: worldBloodDonorDaySky,
  TornCelebration.population: worldPopulationDaySky,
  TornCelebration.tiger: worldTigerDaySky,
  TornCelebration.beer: internationalBeerDaySky,
  TornCelebration.elimination: eliminationSky,
  TornCelebration.tourism: tourismDaySky,
  TornCelebration.caffeineCon: caffeineConSky,
  TornCelebration.halloween: halloweenSky,
  TornCelebration.diabetes: worldDiabetesDaySky,
  TornCelebration.anniversary: tornAnniversarySky,
  TornCelebration.blackFriday: blackFridaySky,
  TornCelebration.slashWednesday: slashWednesdaySky,
  TornCelebration.christmasTown: christmasTownSky,
};

class MenuHeaderSky extends StatefulWidget {
  final SkyTheme theme;
  final bool dark;
  final bool extraDark;
  final Color background;
  final bool still;

  // Shared with layers drawn over it
  final ValueNotifier<double> clock;

  const MenuHeaderSky({
    super.key,
    required this.theme,
    required this.dark,
    required this.extraDark,
    required this.background,
    this.still = false,
    required this.clock,
  });

  @override
  State<MenuHeaderSky> createState() => _MenuHeaderSkyState();
}

class _MenuHeaderSkyState extends State<MenuHeaderSky> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final _clock = widget.clock;
  final _towers = skyTowers();
  late final Ticker _ticker = createTicker(_tick);
  late SkyDecor? _decor = widget.theme.decor?.call(widget.dark);
  Duration _lastFrame = Duration.zero;
  Duration _elapsed = Duration.zero;
  Duration _resumeAt = Duration.zero;
  bool _still = false;
  bool _foreground = (WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed) == AppLifecycleState.resumed;

  void _tick(Duration elapsed) {
    _elapsed = elapsed;
    if (elapsed - _lastFrame < const Duration(milliseconds: 33)) return;
    _lastFrame = elapsed;
    _clock.value = ((_resumeAt + elapsed).inMilliseconds / 1000 / skyLoopSeconds) % 1;
  }

  bool get _stillWanted => widget.still || MediaQuery.disableAnimationsOf(context);

  void _runOrStop() {
    final run = !_still && _foreground;
    if (run && !_ticker.isActive) {
      _lastFrame = Duration.zero;
      _ticker.start();
    } else if (!run && _ticker.isActive) {
      _ticker.stop();
      _resumeAt += _elapsed;
      _elapsed = Duration.zero;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _runOrStop();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = _stillWanted;
    _runOrStop();
  }

  @override
  void didUpdateWidget(MenuHeaderSky old) {
    super.didUpdateWidget(old);
    if (old.theme != widget.theme || old.dark != widget.dark) _decor = widget.theme.decor?.call(widget.dark);
    if (old.still != widget.still) {
      _still = _stillWanted;
      _runOrStop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    const skyline = AssetImage('images/icons/skyline.png');
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: SkyBackPainter(
              clock: _clock,
              still: _still,
              theme: theme,
              decor: _decor,
              dark: widget.dark,
              extraDark: widget.extraDark,
              towers: _towers,
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: skylineHeight + 3,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (theme.snowcap)
                  Transform.translate(
                    offset: const Offset(0, -1.6),
                    child: const Image(
                      image: skyline,
                      fit: BoxFit.fitWidth,
                      alignment: Alignment.bottomCenter,
                      color: Color(0xFFF4F7FB),
                    ),
                  ),
                Image(
                  image: skyline,
                  fit: BoxFit.fitWidth,
                  alignment: Alignment.bottomCenter,
                  opacity: AlwaysStoppedAnimation(widget.dark ? 1 : 0.94),
                ),
              ],
            ),
          ),
          CustomPaint(
            painter: SkyFrontPainter(
              clock: _clock,
              still: _still,
              theme: theme,
              decor: _decor,
              dark: widget.dark,
              background: widget.background,
            ),
          ),
        ],
      ),
    );
  }
}
