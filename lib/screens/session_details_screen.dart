import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/game_types.dart';
import '../models/poker_game_state.dart' show formatBlindValue;
import '../services/firebase_service.dart';
import '../design_system/components/form_drawer.dart';
import 'package:tutorial_coach_mark/tutorial_coach_mark.dart';
import '../onboarding/onboarding_state.dart';
import '../onboarding/onboarding_tour.dart' show buildTooltip, createOnboardingCoachMark;
import '../onboarding/onboarding_prefs.dart';
import '../onboarding/onboarding_progress_bar.dart';
import '../design_system/components/app_toggle.dart';
import '../models/hand_state_machine.dart';
import '../widgets/stack_growth_chart.dart';
import '../widgets/session_end_bankroll_sheet.dart';
import '../widgets/session_leak_chip.dart';
import '../widgets/session_summary_card.dart';
import '../l10n/app_localizations.dart';
import '../services/currency_service.dart';
import '../design_system/constants/colors.dart';
import '../design_system/constants/typography.dart';
import '../design_system/constants/decorations.dart';
import '../design_system/components/bodies/form_fields.dart';
import '../design_system/components/app_text_field.dart';
import '../design_system/components/dialogs/app_dialog.dart';
import '../design_system/components/dialogs/dialog_action_bar.dart';
import '../design_system/components/buttons/primary_pill_button.dart';
import '../design_system/components/buttons/outlined_pill_button.dart';
import '../design_system/components/modals/confirm_dialog.dart';
import '../design_system/components/tween_number.dart';
import 'poker_hand_screen.dart';
import 'home_screen.dart';
import '../widgets/main_shell.dart';
import '../utils/user_facing_error.dart';
import '../utils/decimal_input.dart';
import '../services/app_data_cache.dart';
import '../services/easy_logging.dart';
import '../services/logger_service.dart';
import '../services/hand_flag_service.dart';
import '../services/flag_resolution_loader.dart';
import '../services/stack_timeline.dart';
import '../widgets/easy_logging/pending_flags_card.dart';
import '../models/tracked_session.dart';
import '../services/local_storage_service.dart';
import '../services/hand_delete_service.dart';
import '../services/tracked_session_service.dart';
import '../widgets/playing_card_face.dart';
import '../widgets/tracked_session_widgets.dart';
import '../widgets/single_hand/single_hand_flow.dart';
import 'hand_actions_screen.dart';

class SessionDetailsScreen extends StatefulWidget {
  final String sessionName;
  final double buyInAmount;
  final double startingStack;
  final GameType gameType;
  final double smallBlind;
  final double bigBlind;
  final bool hasBBante;

  // Parameters from active session
  final double? currentStack;
  final String? sessionId;

  // Stack chart data (passed from active session)
  final List<Map<String, dynamic>>? liveStackHistory;
  final List<HandRecord>? completedHands;

  // Session start time for live timer display
  final DateTime? startTime;

  // Hub mode params (non-null = hub mode, null = legacy push-on-top mode)
  final PokerSessionManager? sessionManager;
  final int? heroSeat;
  final int? initialButtonPosition;
  final double? ante;

  /// "Track a session" mode: no seats, blinds or session manager. The main
  /// button is always Log a hand (single-hand flow, saved inside this session).
  final TrackedSession? tracked;

  const SessionDetailsScreen({
    super.key,
    required this.sessionName,
    required this.buyInAmount,
    required this.startingStack,
    required this.gameType,
    required this.smallBlind,
    required this.bigBlind,
    required this.hasBBante,
    this.currentStack,
    this.sessionId,
    this.startTime,
    this.liveStackHistory,
    this.completedHands,
    this.sessionManager,
    this.heroSeat,
    this.initialButtonPosition,
    this.ante,
    this.tracked,
  });

  @override
  State<SessionDetailsScreen> createState() => _SessionDetailsScreenState();
}

class _SessionDetailsScreenState extends State<SessionDetailsScreen> {
  /// Hub mode: SessionDetailsScreen is the base screen, launched from setup.
  /// Legacy mode: pushed on top of PokerHandScreen via ⓘ button.
  bool get _isHubMode => widget.sessionManager != null;

  /// Track-a-session hub (see [SessionDetailsScreen.tracked]).
  bool get _tracked => widget.tracked != null;

  // Tracked mode: the hands saved inside this session.
  List<Map<String, dynamic>> _trackedHands = [];

  // Stack management
  late double _currentStack;
  late double _initialStack;

  // Timer management
  Timer? _timer;
  Duration _sessionDuration = Duration.zero;
  DateTime? _sessionStartTime;

  // Stats
  int _handsLogged = 0;
  double _biggestPot = 0.0;

  // Rebuy tracking
  List<Map<String, dynamic>> _rebuys = [];
  double _totalBuyIn = 0.0;
  List<Map<String, dynamic>> _stackHistory = [];

  // Average growth tracking (for tournaments)
  double _averageGrowth = 0.0;

  // Current blinds (can be updated during session)
  double _currentSmallBlind = 0.0;
  double _currentBigBlind = 0.0;
  bool _currentHasBBante = false;

  // Track if blinds were explicitly changed by user
  bool _blindsWereChanged = false;

  // Display mode (persisted via SharedPreferences)
  bool _showBBMode = false;
  static const _bbModeKey = 'session_bb_mode';

  // Completed hands (for chart tooltips with hole cards, position)
  List<HandRecord> _completedHands = [];

  // Chart state
  bool _statsExpanded = false;
  int? _selectedHandIndex;

  // Menu key
  final GlobalKey _dotsKey = GlobalKey();

  // Easy hand logging: flagged hands waiting to be finished.
  List<FlaggedHandRef> _pendingFlags = [];
  Map<String, FlagResolution> _resolutions = const {};
  List<Map<String, dynamic>> _resolvedHandDocs = const [];
  HandFlagService? _flagService;

  // Onboarding GlobalKeys
  final GlobalKey _currentStackCardKey = GlobalKey(debugLabel: 'currentStackCard');
  final GlobalKey _updateStackBtnKey = GlobalKey(debugLabel: 'updateStackBtn');
  final GlobalKey _logHandBtnKey = GlobalKey(debugLabel: 'logHandBtn');
  final GlobalKey _stackChartKey = GlobalKey(debugLabel: 'stackChart');
  final GlobalKey _endSessionRowKey = GlobalKey(debugLabel: 'endSessionRow');
  final GlobalKey _backButtonKey = GlobalKey(debugLabel: 'backButton');

  @override
  void initState() {
    super.initState();
    _currentStack = widget.currentStack ?? widget.startingStack;
    _initialStack = widget.startingStack;
    _totalBuyIn = widget.buyInAmount;

    // Use live stack history from active session
    if (widget.liveStackHistory != null && widget.liveStackHistory!.isNotEmpty) {
      _stackHistory = List<Map<String, dynamic>>.from(widget.liveStackHistory!);
    } else {
      _stackHistory.add({
        'timestamp': DateTime.now().toIso8601String(),
        'stackSize': _currentStack,
        'changeType': 'initial',
        'changeAmount': widget.buyInAmount,
      });
    }

    _currentSmallBlind = widget.smallBlind;
    _currentBigBlind = widget.bigBlind;
    _loadResolutions();
    _currentHasBBante = widget.hasBBante;

    // Initialize completed hands from passed-in data (active session)
    if (widget.completedHands != null && widget.completedHands!.isNotEmpty) {
      _completedHands = List<HandRecord>.from(widget.completedHands!);
    }

    // Use the passed-in start time so the timer shows correct elapsed
    // time immediately, without waiting for the Firebase fetch.
    _sessionStartTime = widget.startTime ?? widget.sessionManager?.sessionStartTime;
    if (_sessionStartTime != null) {
      _sessionDuration = DateTime.now().difference(_sessionStartTime!);
    }

    _resumeSession();
    _loadBBMode();
    _startTimer();
    _initEasyLogging();

    if (_tracked) {
      _loadTrackedHands();
      HandDeleteService.deletions.addListener(_onHandsDeleted);
    } else if (_isHubMode) {
      _scheduleSessionDetailsHubTour();
    } else {
      _scheduleSessionDetailsTour();
    }

    // Stack chart return tour: triggered after hand 2 when user taps ⓘ.
    // This can land on a freshly-pushed (non-hub) SessionDetailsScreen,
    // so check here in initState — not only in the hub pop-back handler.
    if (OnboardingState.isOnboardingActive &&
        OnboardingState.stackChartReturnTourPending) {
      OnboardingState.stackChartReturnTourPending = false;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await Future.delayed(const Duration(milliseconds: 600));
        if (!mounted) return;
        _showStackChartReturnTour();
      });
    }
  }

  // ── Easy hand logging (flag-now-finish-later, stack checkpoints) ──────

  String? get _easySessionId =>
      widget.sessionId ?? widget.sessionManager?.sessionId;

  /// Snapshot at call time: a mid-session flag flip applies at the next
  /// screen visit, never mid-interaction.
  bool get _easy =>
      !_tracked &&
      _easySessionId != null &&
      EasyLogging.supportsSession(
        isDealer: false,
        isTutorial: widget.sessionManager?.isTutorialSession ?? false,
      );

  HandFlagService? get _flags {
    final sm = widget.sessionManager;
    if (sm == null) return null;
    return _flagService ??= HandFlagService.forSession(sm);
  }

  void _initEasyLogging() {
    if (!_easy) return;
    _loadPendingFlags();
  }

  Future<void> _loadPendingFlags() async {
    final sid = _easySessionId;
    if (sid == null || !_easy) return;
    try {
      final list = await (_flags ??
              HandFlagService(store: FirebaseFlagStore(), sessionId: sid))
          .pendingFor(sid);
      if (!mounted) return;
      setState(() => _pendingFlags = list);
    } catch (e) {
      LoggerService.log('Pending flags load failed: $e');
    }
    await _loadResolutions();
  }

  Future<void> _loadResolutions() async {
    final sid = widget.sessionId ?? widget.sessionManager?.sessionId;
    if (sid == null || FlagResolutionLoader.pendingIds(_stackHistory).isEmpty) {
      return;
    }
    final r = await FlagResolutionLoader.loadAll(sid, _stackHistory);
    if (!mounted) return;
    setState(() {
      _resolutions = r.resolutions;
      _resolvedHandDocs = r.resolvedHands;
    });
  }

  /// Tap on a pending dot or its label: finish the first matching open flag.
  Future<void> _finishFlagsById(List<String> flagIds) async {
    for (final ref in _pendingFlags) {
      if (flagIds.contains(ref.cloudId) || flagIds.contains(ref.localId)) {
        await _finishFlag(ref);
        return;
      }
    }
    final sid = _easySessionId;
    if (sid == null) return;
    final done = await FlagResolutionLoader.finish(context, sid, flagIds);
    if (done && mounted) await _loadPendingFlags();
  }

  /// True once the history carries easy-logging data (fold runs, flags, or a
  /// rebuy with its before-stack). Older sessions keep the plain rules.
  bool get _hasEasyKinds => _stackHistory.any((e) =>
      e['changeType'] == 'fold_run' ||
      e['changeType'] == 'pending' ||
      e['stackBefore'] != null);

  /// Tooltip lookup: live hands first, promoted-stub docs as fallback (they
  /// are not part of the manager's completed list).
  ChartHandLookup get _chartHandLookup => handLookupChain(
      handLookupFromRecords(_completedHands),
      handLookupFromMaps(_resolvedHandDocs));

  StackTimelineData get _timeline =>
      StackTimeline.build(_stackHistory, _resolutions);

  /// Plain sessions need two entries; easy-logging sessions show the card
  /// from the first real point, or as soon as a flag is pending.
  bool get _showStackCard {
    if (!_hasEasyKinds) return _stackHistory.length > 1;
    final t = _timeline;
    return t.realPointCount >= 1 || t.hasPending;
  }

  bool get _stackCardHasData {
    if (!_hasEasyKinds) return _stackHistory.length >= 2;
    final t = _timeline;
    return t.points.length >= 2 || t.hasPending;
  }

  bool get _chartInBigBlinds =>
      _showBBMode && widget.gameType != GameType.cash && _hasEasyKinds;

  /// Entries carry their own blind when they have one; the rest follow the
  /// last known blind (see StackTimelineData.inBigBlinds).
  double? _bigBlindForHand(int handNumber) => null;

  Future<void> _finishFlag(FlaggedHandRef ref) async {
    final open = FlagFinishLauncher.open;
    if (open == null) {
      LoggerService.log('FlagFinishLauncher not registered');
      return;
    }
    final done = await open(context, ref);
    if (done && mounted) {
      AppDataCache.markHomeDirty();
      AppDataCache.markSessionsDirty();
      AppDataCache.markStatsDirty();
      widget.sessionManager?.flagResolved();
    }
    if (mounted) await _loadPendingFlags();
  }

  Future<void> _deleteFlag(FlaggedHandRef ref) async {
    final service = _flags ??
        HandFlagService(store: FirebaseFlagStore(), sessionId: ref.sessionId);
    final ok = await service.discard(ref);
    if (!ok && mounted) {
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.errorGeneric)));
    }
    if (mounted) await _loadPendingFlags();
  }

  Future<void> _loadBBMode() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() => _showBBMode = prefs.getBool(_bbModeKey) ?? false);
    }
  }

  Future<void> _saveBBMode(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_bbModeKey, value);
  }

  void _scheduleSessionDetailsTour() {
    if (!OnboardingState.isOnboardingActive ||
        !OnboardingState.sessionDetailsTourPending) return;
    OnboardingState.sessionDetailsTourPending = false;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future.delayed(const Duration(milliseconds: 500));
      if (!mounted) return;
      _showSessionDetailsTour();
    });
  }

  void _scheduleSessionDetailsHubTour() {
    if (!OnboardingState.isOnboardingActive ||
        !OnboardingState.sessionDetailsHubTourPending) return;
    OnboardingState.sessionDetailsHubTourPending = false;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future.delayed(const Duration(milliseconds: 500));
      if (!mounted) return;
      _showSessionDetailsHubTour();
    });
  }

  void _showSessionDetailsHubTour() {
    final l10n = AppLocalizations.of(context);

    final targets = <TargetFocus>[];

    // Step 1: Spotlight the stack card
    if (_currentStackCardKey.currentContext != null) {
      targets.add(
        TargetFocus(
          identify: 'hub_stack_card',
          keyTarget: _currentStackCardKey,
          shape: ShapeLightFocus.RRect,
          radius: 18,
          paddingFocus: 6,
          contents: [
            TargetContent(
              align: ContentAlign.bottom,
              builder: (context, controller) {
                return buildTooltip(
                  title: l10n.onboardingSessionDetailsHubTitle,
                  body: l10n.onboardingSessionDetailsHubBody,
                  onNext: () => controller.next(),
                  context: context,
                );
              },
            ),
          ],
        ),
      );
    }

    // Step 2: Spotlight the 3-dot menu
    if (_dotsKey.currentContext != null) {
      targets.add(
        TargetFocus(
          identify: 'hub_dots_menu',
          keyTarget: _dotsKey,
          shape: ShapeLightFocus.Circle,
          paddingFocus: 12,
          contents: [
            TargetContent(
              align: ContentAlign.bottom,
              builder: (context, controller) {
                return buildTooltip(
                  title: l10n.onboardingHubMenuTitle,
                  body: l10n.onboardingHubMenuBody,
                  onNext: () => controller.next(),
                  context: context,
                );
              },
            ),
          ],
        ),
      );
    }

    // Step 3: Spotlight the "Log a Hand" button
    targets.add(
      TargetFocus(
        identify: 'hub_log_hand',
        keyTarget: _logHandBtnKey,
        shape: ShapeLightFocus.RRect,
        radius: 20,
        paddingFocus: 6,
        contents: [
          TargetContent(
            align: ContentAlign.top,
            builder: (context, controller) {
              return buildTooltip(
                title: l10n.onboardingHubLogHandTitle,
                body: l10n.onboardingHubLogHandBody,
                onNext: () => controller.next(),
                context: context,
                isLast: true,
              );
            },
          ),
        ],
      ),
    );

    final coach = createOnboardingCoachMark(
      targets: targets,
      onFinish: () {
        // Tour finished — advance to phase 4 when user taps "Log a Hand"
      },
      context: context,
    );
    coach.show(context: context);
  }

  void _showStackChartReturnTour() {
    final l10n = AppLocalizations.of(context);

    final targets = <TargetFocus>[];

    if (_stackChartKey.currentContext != null) {
      targets.add(
        TargetFocus(
          identify: 'stack_chart_return',
          keyTarget: _stackChartKey,
          shape: ShapeLightFocus.RRect,
          radius: 18,
          paddingFocus: 6,
          contents: [
            TargetContent(
              align: ContentAlign.custom,
              customPosition: CustomTargetContentPosition(
                top: MediaQueryData.fromView(
                  WidgetsBinding.instance.platformDispatcher.views.first,
                ).size.height *
                    0.12,
              ),
              builder: (context, controller) {
                return buildTooltip(
                  title: l10n.guidedStackChartReturnTitle,
                  body: l10n.guidedStackChartReturnBody,
                  onNext: () => controller.next(),
                  context: context,
                  isLast: true,
                );
              },
            ),
          ],
        ),
      );
    }

    if (targets.isEmpty) {
      // No chart to spotlight — skip to stop session tour
      _showStopSessionTour();
      return;
    }

    final coach = createOnboardingCoachMark(
      targets: targets,
      onFinish: () {
        _showStopSessionTour();
      },
      context: context,
    );
    coach.show(context: context);
  }

  /// Spotlights the stop button and instructs the user to end the session
  /// directly from SessionDetailsScreen.
  void _showStopSessionTour() {
    if (!mounted) return;

    if (_backButtonKey.currentContext == null) return;

    final l10n = AppLocalizations.of(context);
    final targets = <TargetFocus>[
      TargetFocus(
        identify: 'stop_session',
        keyTarget: _backButtonKey,
        shape: ShapeLightFocus.Circle,
        paddingFocus: 12,
        contents: [
          TargetContent(
            align: ContentAlign.bottom,
            builder: (context, controller) {
              return buildTooltip(
                title: l10n.guidedStopSessionTitle,
                body: l10n.guidedStopSessionBody,
                onNext: () => controller.next(),
                context: context,
                isLast: true,
              );
            },
          ),
        ],
      ),
    ];

    final coach = createOnboardingCoachMark(
      targets: targets,
      onFinish: () {
        // User should now tap the stop button to end the session
      },
      context: context,
      hideSkip: true,
    );
    coach.show(context: context);
  }

  void _showEndSessionTour() {
    if (!mounted) return;

    if (_dotsKey.currentContext == null) {
      // Dots menu not visible — fall back to auto-end
      _endSessionFromHub();
      return;
    }

    final l10n = AppLocalizations.of(context);
    final targets = <TargetFocus>[
      TargetFocus(
        identify: 'end_session_dots',
        keyTarget: _dotsKey,
        shape: ShapeLightFocus.Circle,
        paddingFocus: 12,
        contents: [
          TargetContent(
            align: ContentAlign.bottom,
            builder: (context, controller) {
              return buildTooltip(
                title: l10n.guidedEndSessionTitle,
                body: l10n.guidedEndSessionBody,
                onNext: () => controller.next(),
                context: context,
                isLast: true,
              );
            },
          ),
        ],
      ),
    ];

    final coach = createOnboardingCoachMark(
      targets: targets,
      onFinish: () {
        // User dismissed the spotlight — they should now tap the dots menu
        // and select "End Session" themselves. The advanceTo(5) call happens
        // inside _endSessionFromHub() when they actually end the session.
      },
      context: context,
    );
    coach.show(context: context);
  }

  void _showSessionDetailsTour() {
    final l10n = AppLocalizations.of(context);

    final targets = <TargetFocus>[];

    if (_currentStackCardKey.currentContext != null) {
      targets.add(
        TargetFocus(
          identify: 'current_stack_card',
          keyTarget: _currentStackCardKey,
          shape: ShapeLightFocus.RRect,
          radius: 18,
          paddingFocus: 6,
          contents: [
            TargetContent(
              align: ContentAlign.bottom,
              builder: (context, controller) {
                return buildTooltip(
                  title: l10n.guidedCurrentStackTitle,
                  body: l10n.guidedCurrentStackBody,
                  onNext: () => controller.next(),
                  context: context,
                );
              },
            ),
          ],
        ),
      );
    }
    targets.add(
      TargetFocus(
        identify: 'update_stack_button',
        keyTarget: _updateStackBtnKey,
        shape: ShapeLightFocus.RRect,
        radius: 20,
        paddingFocus: 6,
        contents: [
          TargetContent(
            align: ContentAlign.bottom,
            builder: (context, controller) {
              return buildTooltip(
                title: l10n.guidedUpdateStackTitle,
                body: l10n.guidedUpdateStackBody,
                onNext: () => controller.next(),
                context: context,
              );
            },
          ),
        ],
      ),
    );
    if (_stackChartKey.currentContext != null) {
      targets.add(
        TargetFocus(
          identify: 'stack_chart',
          keyTarget: _stackChartKey,
          shape: ShapeLightFocus.RRect,
          radius: 18,
          paddingFocus: 6,
          contents: [
            TargetContent(
              align: ContentAlign.custom,
              customPosition: CustomTargetContentPosition(
                top: MediaQueryData.fromView(
                  WidgetsBinding.instance.platformDispatcher.views.first,
                ).size.height *
                    0.12,
              ),
              builder: (context, controller) {
                return buildTooltip(
                  title: l10n.guidedStackChartTitle,
                  body: l10n.guidedStackChartBody,
                  onNext: () => controller.next(),
                  context: context,
                );
              },
            ),
          ],
        ),
      );
    }
    targets.add(
      TargetFocus(
        identify: 'go_back_to_hand',
        keyTarget: _logHandBtnKey,
        shape: ShapeLightFocus.RRect,
        radius: 20,
        paddingFocus: 6,
        contents: [
          TargetContent(
            align: ContentAlign.top,
            builder: (context, controller) {
              return buildTooltip(
                title: l10n.guidedDetailsBackTitle,
                body: l10n.guidedDetailsBackBody,
                onNext: () => controller.next(),
                context: context,
                isLast: true,
              );
            },
          ),
        ],
      ),
    );

    final coach = createOnboardingCoachMark(
      targets: targets,
      onFinish: () {
        // Tour overlay dismissed
      },
      context: context,
    );
    coach.show(context: context);
  }

  Future<void> _resumeSession() async {
    if (widget.sessionId != null) {
      try {
        Map<String, dynamic>? sessionData;
        try {
          // Tracked: cloud first, SQLite fallback, so a failed cloud read
          // never resets total invested to the bare buy-in.
          sessionData = await FirebaseService.getSession(widget.sessionId!);
          if (sessionData == null && _tracked) {
            sessionData = await LocalStorageService.getSession(widget.sessionId!);
          }
        } catch (e) {
          // Fallback handled elsewhere
        }

        if (sessionData != null) {
          setState(() {
            _totalBuyIn = sessionData!['totalBuyIn']?.toDouble() ?? _totalBuyIn;
            _handsLogged = _tracked
                ? (sessionData['totalHands'] as num?)?.toInt() ?? 0
                : sessionData['handsLogged'] ?? 0;
            _biggestPot = sessionData['biggestPot']?.toDouble() ?? 0.0;

            if (widget.gameType == GameType.tournament) {
              _averageGrowth = sessionData['averageGrowth']?.toDouble() ?? 0.0;
            }

            if (sessionData['rebuys'] != null) {
              _rebuys = LocalStorageService.decodeRebuys(sessionData['rebuys']);
            }

            if (sessionData['startTime'] != null) {
              try {
                if (sessionData['startTime'] is DateTime) {
                  _sessionStartTime = sessionData['startTime'] as DateTime;
                } else if (sessionData['startTime'] is String) {
                  _sessionStartTime = DateTime.parse(sessionData['startTime']);
                }
              } catch (e) {
                debugPrint('Error parsing session start time: $e');
              }
            }
          });
        }
      } catch (e) {}
    }

    if (_sessionStartTime == null) {
      _sessionStartTime = DateTime.now();
    }

    // Compute elapsed time immediately so the display doesn't flash 0:00
    // when navigating back to this screen mid-session.
    if (mounted) {
      setState(() {
        _sessionDuration = DateTime.now().difference(_sessionStartTime!);
      });
    }
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        if (_sessionStartTime != null) {
          _sessionDuration = DateTime.now().difference(_sessionStartTime!);
        }
      });
    });
  }

  @override
  void dispose() {
    if (_tracked) HandDeleteService.deletions.removeListener(_onHandsDeleted);
    _timer?.cancel();
    super.dispose();
  }

  double get stackGrowthPercentage {
    if (_initialStack == 0) return 0;
    return ((_currentStack - _initialStack) / _initialStack) * 100;
  }

  Color get stackColor {
    if (_currentStack == _initialStack) {
      return Colors.white;
    } else if (_currentStack > _initialStack) {
      return AppColors.accentPrimary;
    } else {
      return Colors.red;
    }
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final hours = twoDigits(duration.inHours);
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return "$hours:$minutes:$seconds";
  }

  String _formatStackValue(double value) {
    if (!_tracked && _showBBMode && _currentBigBlind > 0) {
      final bbValue = value / _currentBigBlind;
      return '${bbValue.toStringAsFixed(1)} BB';
    } else {
      return widget.gameType == GameType.cash
          ? CurrencyService.formatCash(value)
          : value.toStringAsFixed(0);
    }
  }

  // ─── Dialogs ───

  Future<void> _showUpdateStackDialog() async {
    final l10n = AppLocalizations.of(context);
    final newStackController = TextEditingController(text: _currentStack.toString());
    final noteController = TextEditingController();
    Map<String, dynamic>? result;

    await FormDrawer.show(
      context: context,
      title: l10n.individualUpdateCurrentStack,
      heightFraction: 0.62,
      onSave: () {
        final value = parseDecimal(newStackController.text);
        if (value != null) {
          result = {
            'stack': value,
            'note': noteController.text.trim(),
          };
          Navigator.pop(context);
        }
      },
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Column(
          children: [
            // Current Stack display
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    l10n.individualCurrentStack,
                    style: AppTypography.ibm(
                      fontSize: 17,
                      color: Colors.white.withValues(alpha: 0.5),
                      fontWeight: FontWeight.w400,
                      height: 1.44,
                    ),
                  ),
                  Text(
                    widget.gameType == GameType.cash
                        ? CurrencyService.formatCash(_currentStack)
                        : _currentStack.toStringAsFixed(0),
                    style: AppTypography.ibm(
                      color: AppColors.accentPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Container(height: 1, color: AppColors.bgOverlay),
            // New Total field
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: TextField(
                controller: newStackController,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [DecimalInputFormatter()],
                style: AppTypography.ibm(
                  fontSize: 17,
                  color: Colors.white,
                  fontWeight: FontWeight.w400,
                  height: 1.44,
                ),
                decoration: InputDecoration(
                  hintText: l10n.individualEnterNewTotalStack,
                  hintStyle: AppTypography.ibm(
                    fontSize: 17,
                    color: Colors.white.withValues(alpha: 0.5),
                    fontWeight: FontWeight.w400,
                    height: 1.44,
                  ),
                  prefixText: widget.gameType == GameType.cash ? CurrencyService.prefixText : '',
                  suffixText: widget.gameType == GameType.cash ? CurrencyService.suffixText : null,
                  prefixStyle: AppTypography.ibm(
                    fontSize: 17,
                    color: Colors.white,
                    fontWeight: FontWeight.w400,
                  ),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  contentPadding: EdgeInsets.zero,
                  isDense: true,
                ),
              ),
            ),
            Container(height: 1, color: AppColors.bgOverlay),
            // Note field
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: TextField(
                controller: noteController,
                style: AppTypography.ibm(
                  fontSize: 17,
                  color: Colors.white,
                  fontWeight: FontWeight.w400,
                  height: 1.44,
                ),
                decoration: InputDecoration(
                  hintText: l10n.individualNoteHint,
                  hintStyle: AppTypography.ibm(
                    fontSize: 17,
                    color: Colors.white.withValues(alpha: 0.5),
                    fontWeight: FontWeight.w400,
                    height: 1.44,
                  ),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  contentPadding: EdgeInsets.zero,
                  isDense: true,
                ),
                maxLines: 3,
                minLines: 2,
                maxLength: 100,
                buildCounter: (context, {required currentLength, required isFocused, maxLength}) => null,
              ),
            ),
          ],
        ),
      ),
    );

    if (result != null) {
      final newStack = result!['stack'] as double;
      final note = result!['note'] as String;
      if (newStack >= 0) {
        final previousStack = _currentStack;
        final stackChange = newStack - previousStack;

        setState(() {
          _currentStack = newStack;
          final entry = <String, dynamic>{
            'timestamp': DateTime.now().toIso8601String(),
            'stackSize': newStack,
            'changeType': stackChange >= 0 ? 'manual_increase' : 'manual_decrease',
            'changeAmount': stackChange.abs(),
          };
          if (note.isNotEmpty) {
            entry['note'] = note;
          }
          // Easy logging: anchor the entry in the hand sequence.
          final sm = widget.sessionManager;
          if (_easy && sm != null) entry['handNumber'] = sm.lastHandNumber;
          _stackHistory.add(entry);
        });

        if (widget.sessionId != null) {
          FirebaseService.updateIndividualSession(
            sessionId: widget.sessionId!,
            currentStack: _currentStack,
            stackHistory: _stackHistory,
          ).catchError((e) {});
          _mirrorTrackedMoney();
        }
      }
    }
  }

  /// Tracked session: copies the running money into SQLite (the fallback row).
  void _mirrorTrackedMoney() {
    if (!_tracked || widget.sessionId == null) return;
    TrackedSessionService.mirrorMoney(widget.sessionId!,
        currentStack: _currentStack,
        totalBuyIn: _totalBuyIn,
        rebuys: _rebuys,
        stackHistory: _stackHistory);
  }

  void _showOptionsMenu() {
    final l10n = AppLocalizations.of(context);
    final RenderBox renderBox = _dotsKey.currentContext!.findRenderObject() as RenderBox;
    final Offset offset = renderBox.localToGlobal(Offset.zero);
    final Size size = renderBox.size;
    showDialog(
      context: context,
      barrierColor: Colors.transparent,
      useSafeArea: false,
      builder: (context) => Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(color: Colors.transparent),
            ),
          ),
          Positioned(
            right: 16,
            top: offset.dy + size.height + 4,
            child: Material(
              color: Colors.transparent,
              child: Container(
                width: 184,
                decoration: BoxDecoration(
                  color: AppColors.paper,
                  borderRadius: BorderRadius.circular(AppDecorations.radius18),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.45),
                      blurRadius: 34,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _MenuActionRow(
                      icon: Icons.add_circle_outline,
                      iconColor: AppColors.accentPrimary,
                      label: l10n.individualRebuy,
                      labelColor: Colors.white,
                      onTap: () {
                        Navigator.pop(context);
                        _showRebuyDialog();
                      },
                    ),
                    Container(
                      height: 1,
                      color: Colors.white.withValues(alpha: 0.06),
                    ),
                    _MenuActionRow(
                      icon: Icons.attach_money,
                      iconColor: AppColors.accentPrimary,
                      label: l10n.individualAddOn,
                      labelColor: Colors.white,
                      onTap: () {
                        Navigator.pop(context);
                        _showAddOnDialog();
                      },
                    ),
                    if (_tracked) ...[
                      Container(
                        height: 1,
                        color: Colors.white.withValues(alpha: 0.06),
                      ),
                      _MenuActionRow(
                        icon: Icons.stop_circle_outlined,
                        iconColor: AppColors.accentDanger,
                        label: l10n.sessionDetailsEndSession,
                        labelColor: AppColors.accentDanger,
                        destructive: true,
                        onTap: () {
                          Navigator.pop(context);
                          _endTracked();
                        },
                      ),
                      Container(
                        height: 1,
                        color: Colors.white.withValues(alpha: 0.06),
                      ),
                      _MenuActionRow(
                        icon: Icons.delete_outline,
                        iconColor: AppColors.accentDanger,
                        label: l10n.trackedDiscardMenu,
                        labelColor: AppColors.accentDanger,
                        destructive: true,
                        onTap: () {
                          Navigator.pop(context);
                          _discardTracked();
                        },
                      ),
                    ],
                    if (_isHubMode) ...[
                      Container(
                        height: 1,
                        color: Colors.white.withValues(alpha: 0.06),
                      ),
                      _MenuActionRow(
                        rowKey: _endSessionRowKey,
                        icon: Icons.stop_circle_outlined,
                        iconColor: AppColors.accentDanger,
                        label: l10n.sessionDetailsEndSession,
                        labelColor: AppColors.accentDanger,
                        destructive: true,
                        onTap: () {
                          Navigator.pop(context);
                          _endSessionFromHub();
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showUpdateBlindsDialog() async {
    final l10n = AppLocalizations.of(context);
    final smallBlindController = TextEditingController(text: formatBlindValue(_currentSmallBlind));
    final bigBlindController = TextEditingController(text: formatBlindValue(_currentBigBlind));

    Widget buildBlindField(
      String label,
      TextEditingController ctrl, {
      bool autofocus = false,
    }) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTypography.ibm(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          TextField(
            controller: ctrl,
            autofocus: autofocus,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [DecimalInputFormatter()],
            style: AppTypography.ibm(
              fontSize: 15,
              color: AppColors.textPrimary,
            ),
            decoration: InputDecoration(
              filled: true,
              fillColor: AppColors.bgSurface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppDecorations.radiusMd),
                borderSide: const BorderSide(color: AppColors.borderStrong),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppDecorations.radiusMd),
                borderSide: const BorderSide(color: AppColors.borderStrong),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppDecorations.radiusMd),
                borderSide: const BorderSide(
                    color: AppColors.accentPrimary, width: 1.5),
              ),
              contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16, vertical: 12),
            ),
          ),
        ],
      );
    }

    final result = await AppDialog.show<Map<String, double>>(
      context,
      title: l10n.individualUpdateBlinds,
      subtitle: l10n.handTakesEffectNextHand,
      body: Row(
        children: [
          Expanded(
            child: buildBlindField(
              l10n.setupSmallBlind,
              smallBlindController,
              autofocus: true,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: buildBlindField(l10n.setupBigBlind, bigBlindController),
          ),
        ],
      ),
      actions: Builder(
        builder: (ctx) => Row(
          children: [
            Expanded(
              child: OutlinedPillButton(
                label: l10n.commonCancel,
                onTap: () => Navigator.pop(ctx),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: PrimaryPillButton(
                label: l10n.commonApply,
                onTap: () {
                  final sb = parseDecimal(smallBlindController.text);
                  final bb = parseDecimal(bigBlindController.text);
                  if (sb != null && bb != null && sb > 0 && bb >= sb) {
                    Navigator.pop(ctx, {'smallBlind': sb, 'bigBlind': bb});
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );

    if (result != null) {
      setState(() {
        _currentSmallBlind = result['smallBlind']!;
        _currentBigBlind = result['bigBlind']!;
        _blindsWereChanged = true;
      });

      if (widget.sessionId != null) {
        FirebaseService.updateIndividualSession(
          sessionId: widget.sessionId!,
          smallBlind: _currentSmallBlind,
          bigBlind: _currentBigBlind,
          hasBBante: _currentHasBBante,
        ).catchError((e) {});
      }
    }
  }

  // ─── Track a session ───

  Future<void> _loadTrackedHands() async {
    final id = widget.sessionId;
    if (id == null) return;
    final hands = await TrackedSessionService.loadHands(id);
    if (!mounted) return;
    setState(() {
      _trackedHands = hands;
      _handsLogged = hands.length;
    });
  }

  Future<void> _logHandInSession() async {
    final t = widget.tracked!;
    await SingleHandFlow.run(
      context,
      session: SingleHandSessionTarget(t.id, t.name, t.gameType),
    );
    if (mounted) {
      _loadTrackedHands();
      _refreshTrackedBlinds();
    }
  }

  /// The hand setup may have moved the session to other blinds.
  Future<void> _refreshTrackedBlinds() async {
    try {
      final s = await TrackedSessionService.load(widget.tracked!.id);
      if (s == null || !s.hasBlinds || !mounted) return;
      setState(() {
        _currentSmallBlind = s.smallBlind;
        _currentBigBlind = s.bigBlind;
        _currentHasBBante = s.hasBBante;
      });
    } catch (_) {}
  }

  Future<void> _endTracked() async {
    final t = widget.tracked!;
    final cash = t.gameType == GameType.cash;
    final minutes = _sessionDuration.inMinutes;
    final res = await SessionEndBankrollSheet.show(
      context: context,
      gameType: t.gameType,
      profitLoss: cash ? _currentStack - _totalBuyIn : null,
      totalBuyIn: _totalBuyIn,
      durationMinutes: minutes,
    );
    // X on the sheet = cancel: the session keeps running.
    if (res == null || !mounted) return;
    try {
      await TrackedSessionService.finish(t,
          totalBuyIn: _totalBuyIn,
          result: TrackedSessionResult.fromSheet(res));
      if (!mounted) return;
      await SessionSummaryCard.show(
        context: context,
        data: SessionSummaryData(
          sessionName: t.name,
          gameType: t.gameType,
          profitLoss: (res['profitLoss'] as num?)?.toDouble() ?? 0,
          totalBuyIn: _totalBuyIn,
          handsPlayed: _handsLogged,
          biggestPot: 0,
          durationMinutes: minutes,
          finishedPlace: res['finishedPlace'] as int?,
          fieldSize: res['fieldSize'] as int?,
          prizeWon: res['prizeWon'] as double?,
        ),
      );
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(UserFacingError.message(e)),
        backgroundColor: Colors.red,
      ));
    }
  }

  /// D24: discarding a session with logged hands says how many go with it.
  Future<void> _discardTracked() async {
    final t = widget.tracked!;
    final count = await TrackedSessionService.handCount(t.id);
    if (!mounted) return;
    final ok = await TrackedDiscardDialog.confirm(context, count);
    if (!ok || !mounted) return;
    try {
      await TrackedSessionService.discard(t.id);
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(UserFacingError.message(e)),
        backgroundColor: Colors.red,
      ));
    }
  }

  Future<void> _openTrackedHand(Map<String, dynamic> hand) async {
    final seat = hand['heroSeatNumber'];
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) =>
          HandActionsScreen(hand: hand, ourSeat: seat is int ? seat : null),
    ));
    // Back from hand details (a hand may have been deleted there).
    if (mounted) _loadTrackedHands();
  }

  void _onHandsDeleted() {
    if (mounted) _loadTrackedHands();
  }

  Widget _buildTrackedHands(AppLocalizations l10n) {
    final w = PlayingCardFace.responsiveWidth(context) * 0.6;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Text(
            l10n.trackedHandsTitle(_trackedHands.length),
            style: AppTypography.ibm(
                fontSize: 17,
                color: Colors.white,
                fontWeight: FontWeight.w600),
          ),
        ),
        for (final h in _trackedHands)
          GestureDetector(
            key: ValueKey('tracked-hand-${h['handNumber']}'),
            behavior: HitTestBehavior.opaque,
            onTap: () => _openTrackedHand(h),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: Row(
                children: [
                  Text('#${h['handNumber']}',
                      style: AppTypography.ibm(
                          fontSize: 15, color: AppColors.textSecondary)),
                  const SizedBox(width: 12),
                  for (final c in _heroCards(h))
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: PlayingCardFace(c, width: w),
                    ),
                  const Spacer(),
                  Text('${h['heroPositionName'] ?? ''}',
                      style: AppTypography.ibm(
                          fontSize: 14, color: AppColors.textSecondary)),
                ],
              ),
            ),
          ),
      ],
    );
  }

  List<String> _heroCards(Map<String, dynamic> hand) {
    final c = hand['ourHoleCards'];
    if (c is! Map) return const [];
    return [
      for (final k in const ['card1', 'card2'])
        if ('${c[k] ?? ''}'.isNotEmpty) '${c[k]}'
    ];
  }

  void _goBackToHand() {
    if (_tracked) {
      _logHandInSession();
      return;
    }
    if (OnboardingState.isOnboardingActive && !_isHubMode) {
      // During tour, stop button ends session — pop with endSession flag
      // so PokerHandScreen handles the actual session end.
      final Map<String, dynamic> result = {
        'updatedStack': _currentStack,
        'totalBuyIn': _totalBuyIn,
        'stackHistory': _stackHistory,
        'endSession': true,
      };
      Navigator.pop(context, result);
      return;
    }

    if (_isHubMode) {
      _navigateToHandLogging();
    } else {
      final Map<String, dynamic> result = {
        'updatedStack': _currentStack,
        'totalBuyIn': _totalBuyIn,
        'stackHistory': _stackHistory,
      };

      if (_blindsWereChanged) {
        result['smallBlind'] = _currentSmallBlind;
        result['bigBlind'] = _currentBigBlind;
        result['hasBBante'] = _currentHasBBante;
      }

      Navigator.pop(context, result);
    }
  }

  Future<void> _navigateToHandLogging() async {
    if (!_isHubMode) return;
    final sm = widget.sessionManager!;

    // Sync any blind changes made in session details back to session manager
    if (_blindsWereChanged) {
      sm.smallBlind = _currentSmallBlind;
      sm.bigBlind = _currentBigBlind;
    }

    // Advance onboarding to phase 4 (hand logging)
    if (OnboardingState.isOnboardingActive && OnboardingState.currentPhase < 4) {
      OnboardingState.advanceTo(4);
    }

    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (context) => PokerHandScreen(
          smallBlind: _currentSmallBlind,
          bigBlind: _currentBigBlind,
          numberOfPlayers: 9,
          gameType: widget.gameType,
          hasBBante: _currentHasBBante,
          ante: widget.ante ?? (_currentHasBBante ? _currentBigBlind : 0),
          sessionName: widget.sessionName,
          buyInAmount: widget.buyInAmount,
          startingStack: widget.startingStack,
          initialSeat: widget.heroSeat,
          initialButtonPosition: widget.initialButtonPosition,
          sessionManager: sm,
        ),
      ),
    );

    // Update state from hand logging results
    if (result != null && mounted) {
      setState(() {
        if (result['updatedStack'] != null) {
          _currentStack = (result['updatedStack'] as num).toDouble();
        }
        if (result['totalBuyIn'] != null) {
          _totalBuyIn = (result['totalBuyIn'] as num).toDouble();
        }
        if (result['stackHistory'] != null) {
          _stackHistory = List<Map<String, dynamic>>.from(result['stackHistory']);
        }
        if (result['smallBlind'] != null) {
          _currentSmallBlind = (result['smallBlind'] as num).toDouble();
        }
        if (result['bigBlind'] != null) {
          _currentBigBlind = (result['bigBlind'] as num).toDouble();
        }
        if (result['handsLogged'] != null) {
          _handsLogged = result['handsLogged'] as int;
        }
        if (result['biggestPot'] != null) {
          _biggestPot = (result['biggestPot'] as num).toDouble();
        }
        if (result['completedHands'] != null) {
          _completedHands = List<HandRecord>.from(result['completedHands']);
        }
      });
    }

    if (mounted && _easy) _loadPendingFlags();

    // If PokerHandScreen ended the session (e.g. via stop button), navigate home
    if (result != null && result['sessionEnded'] == true && mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      return;
    }

    // After returning from hand logging during onboarding: show stack chart tour.
    // Use two post-frame callbacks to ensure the widget tree has fully rebuilt
    // with the updated _stackHistory before checking _stackChartKey.
    if (OnboardingState.isOnboardingActive &&
        OnboardingState.stackChartReturnTourPending &&
        mounted) {
      OnboardingState.stackChartReturnTourPending = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          await Future.delayed(const Duration(milliseconds: 600));
          if (!mounted) return;
          _showStackChartReturnTour();
        });
      });
    }
  }

  Future<void> _handleHubBackButton() async {
    if (!_isHubMode) {
      _goBackToHand();
      return;
    }

    final l10n = AppLocalizations.of(context);
    final confirmed = await ConfirmDialog.confirm(
      context,
      title: l10n.sessionDetailsLeaveConfirmTitle,
      message: l10n.sessionDetailsLeaveConfirmBody,
      confirmLabel: l10n.sessionDetailsEndSession,
    );

    if (confirmed == true && mounted) {
      await _endSessionFromHub();
    }
  }

  Future<void> _endSessionFromHub() async {
    if (!_isHubMode) return;
    final sm = widget.sessionManager!;

    try {
      // Capture final stack
      final ourSeat = sm.ourSeatNumber ?? widget.heroSeat;
      if (ourSeat != null) {
        final finalStack = _currentStack;
        sm.addFinalStackEntry(finalStack);
      }

      await sm.endSession();

      if (!mounted) return;

      // Show bankroll sheet (skip for tutorial)
      final isTourSession = OnboardingState.isOnboardingActive;
      final stackHistory = sm.stackHistory;
      Map<String, dynamic>? bankrollResult;

      if (stackHistory.isNotEmpty && !isTourSession) {
        final lastStack = (stackHistory.last['stackSize'] as num).toDouble();
        final profit = lastStack - sm.totalBuyIn;
        final sessionDuration = sm.sessionStartTime != null
            ? DateTime.now().difference(sm.sessionStartTime!).inMinutes
            : null;
        bankrollResult = await SessionEndBankrollSheet.show(
          context: context,
          gameType: sm.gameType,
          profitLoss: profit,
          totalBuyIn: sm.totalBuyIn,
          durationMinutes: sessionDuration,
        );
        // Easy logging, flags open: the cash-out becomes the final anchor.
        if (bankrollResult != null &&
            sm.flagsOpenCount > 0 &&
            sm.gameType == GameType.cash) {
          final profit = (bankrollResult['profitLoss'] as num?)?.toDouble();
          if (profit != null) {
            await sm.applyFinalStackAnchor(profit + sm.totalBuyIn);
          }
        }

        // Save tournament finish data
        if (bankrollResult != null) {
          final fPlace = bankrollResult['finishedPlace'] as int?;
          final fSize = bankrollResult['fieldSize'] as int?;
          final fPrize = bankrollResult['prizeWon'] as double?;
          if (fPlace != null || fSize != null || fPrize != null) {
            try {
              await FirebaseService.updateIndividualSession(
                sessionId: sm.sessionId!,
                finishedPlace: fPlace,
                fieldSize: fSize,
                prizeWon: fPrize,
              );
            } catch (_) {}
          }
        }
      }

      if (!mounted) return;

      // Show session summary (skip for tutorial — no meaningful data)
      if (stackHistory.isNotEmpty && !isTourSession) {
        final double profitLoss;
        final int? finishedPlace;
        final int? fieldSize;
        final double? prizeWon;
        if (bankrollResult != null) {
          profitLoss = (bankrollResult['profitLoss'] as num?)?.toDouble() ?? 0.0;
          finishedPlace = bankrollResult['finishedPlace'] as int?;
          fieldSize = bankrollResult['fieldSize'] as int?;
          prizeWon = bankrollResult['prizeWon'] as double?;
        } else if (widget.gameType == GameType.cash) {
          final lastStack = (stackHistory.last['stackSize'] as num).toDouble();
          profitLoss = lastStack - sm.totalBuyIn;
          finishedPlace = null;
          fieldSize = null;
          prizeWon = null;
        } else {
          profitLoss = 0.0;
          finishedPlace = null;
          fieldSize = null;
          prizeWon = null;
        }

        final duration = sm.sessionStartTime != null
            ? DateTime.now().difference(sm.sessionStartTime!).inMinutes
            : 0;

        await SessionSummaryCard.show(
          context: context,
          // Per-session leak feedback (hidden for tutorial sessions; the
          // chip also self-gates on the leak_detector feature flag).
          footer: !sm.isTutorialSession && sm.sessionId != null
              ? SessionLeakChip(sessionId: sm.sessionId!)
              : null,
          data: SessionSummaryData(
            sessionName: widget.sessionName,
            gameType: widget.gameType,
            profitLoss: profitLoss,
            totalBuyIn: sm.totalBuyIn,
            handsPlayed: sm.completedHands.length,
            biggestPot: sm.biggestPot,
            biggestPotBB: sm.biggestPotBB,
            durationMinutes: duration,
            finishedPlace: finishedPlace,
            fieldSize: fieldSize,
            prizeWon: prizeWon,
            biggestPotWonCards: sm.biggestPotWonCards,
            biggestPotLostCards: sm.biggestPotLostCards,
          ),
        );
      }

      if (!mounted) return;

      // Navigate home
      if (OnboardingState.isOnboardingActive) {
        // Pop to existing MainShell — advanceTo(5) notifies HomeScreen's
        // listener which triggers the SessionResultTour immediately.
        OnboardingState.advanceTo(5);
        Navigator.of(context).popUntil((route) => route.isFirst);
      } else {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(UserFacingError.message(e)),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<bool?> _showRebuyConfirmationDialog() async {
    final l10n = AppLocalizations.of(context);
    return ConfirmDialog.confirm(
      context,
      title: l10n.individualConfirmRebuy,
      message:
          '${l10n.individualRebuyCurrentStack(_formatStackValue(_currentStack))}\n\n${l10n.individualRebuyReplaceMessage}',
      confirmLabel: l10n.individualProceedWithRebuy,
    );
  }

  Future<void> _showAddOnDialog() async {
    final l10n = AppLocalizations.of(context);
    final isTournament = widget.gameType == GameType.tournament;
    final priceController = TextEditingController();
    final chipsController = TextEditingController();

    final result = await AppDialog.show<Map<String, dynamic>>(
      context,
      title: l10n.individualAddOn,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isTournament
                ? l10n.individualAddOnDescriptionTournament
                : l10n.individualAddOnDescription,
            style: AppTypography.ibm(
              color: AppColors.textSecondary,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 20),
          AppFormField(
            controller: priceController,
            label: isTournament
                ? l10n.individualAddOnPrice
                : l10n.individualAddOnAmount,
            prefixText: CurrencyService.prefixText,
            suffixText: CurrencyService.suffixText,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [DecimalInputFormatter()],
            autofocus: true,
          ),
          if (isTournament) ...[
            const SizedBox(height: 16),
            AppFormField(
              controller: chipsController,
              label: l10n.individualAddOnChips,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [DecimalInputFormatter()],
            ),
          ],
        ],
      ),
      actions: DialogActionBar(
        confirmLabel: l10n.individualAddOnConfirm,
        confirmColor: AppColors.accentPrimary,
        confirmTextColor: AppColors.textInverse,
        autoDismiss: false,
        onConfirm: () {
          final price = parseDecimal(priceController.text);
          if (price == null || price <= 0) return;
          if (isTournament) {
            final chips = parseDecimal(chipsController.text);
            if (chips == null || chips <= 0) return;
            Navigator.pop(context, {'price': price, 'chips': chips});
          } else {
            Navigator.pop(context, {'price': price, 'chips': price});
          }
        },
      ),
    );

    if (result != null) {
      final price = result['price'] as double;
      final chips = result['chips'] as double;
      final noteText = widget.gameType == GameType.tournament
          ? 'Add-on: ${chips.toInt()} chips (${CurrencyService.formatCash(price)})'
          : 'Add-on: ${CurrencyService.formatCash(price)}';

      setState(() {
        _totalBuyIn += price;
        _currentStack += chips;
        _stackHistory.add({
          'timestamp': DateTime.now().toIso8601String(),
          'stackSize': _currentStack,
          'changeType': 'manual_increase',
          'changeAmount': chips,
          'note': noteText,
          // Money paid for the add-on (changeAmount is chips): analytics
          // counts it and adds the price to "Total invested".
          'price': price,
          'kind': 'addon',
          if (_easy && widget.sessionManager != null)
            'handNumber': widget.sessionManager!.lastHandNumber,
        });
      });

      if (widget.sessionId != null) {
        FirebaseService.updateIndividualSession(
          sessionId: widget.sessionId!,
          currentStack: _currentStack,
          totalBuyIn: _totalBuyIn,
          stackHistory: _stackHistory,
        ).catchError((e) {});
        _mirrorTrackedMoney();
      }
    }
  }

  Future<void> _showRebuyDialog() async {
    final l10n = AppLocalizations.of(context);
    if (_currentStack > 0) {
      final confirmed = await _showRebuyConfirmationDialog();
      if (confirmed != true) return;
    }
    final rebuyAmountController = TextEditingController();
    final stackSizeController = TextEditingController();

    final result = await AppDialog.show<Map<String, dynamic>>(
      context,
      title: l10n.individualRebuy,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.gameType == GameType.cash
                ? l10n.individualEnterRebuyAmount
                : l10n.individualEnterRebuyAmountAndStack,
            style: AppTypography.ibm(
              color: AppColors.textSecondary,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 20),
          AppFormField(
            controller: rebuyAmountController,
            label: l10n.individualRebuyAmount,
            prefixText: CurrencyService.prefixText,
            suffixText: CurrencyService.suffixText,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [DecimalInputFormatter()],
            autofocus: true,
          ),
          if (widget.gameType == GameType.tournament) ...[
            const SizedBox(height: 16),
            AppFormField(
              controller: stackSizeController,
              label: l10n.individualNewStackSize,
              hintText: l10n.individualChipCountAfterRebuy,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [DecimalInputFormatter()],
            ),
          ],
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.bgElevated,
              borderRadius: BorderRadius.circular(AppDecorations.radiusMd),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.individualSessionInfo,
                  style: AppTypography.ibm(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.individualTotalInvestedAmount(
                      _totalBuyIn.toStringAsFixed(2)),
                  style: AppTypography.ibm(
                      color: AppColors.textSecondary, fontSize: 12),
                ),
                Text(
                  l10n.individualCurrentStackAmount(
                      _formatStackValue(_currentStack)),
                  style: AppTypography.ibm(
                      color: AppColors.textSecondary, fontSize: 12),
                ),
                Text(
                  l10n.individualRebuysCount(_rebuys.length),
                  style: AppTypography.ibm(
                      color: AppColors.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: DialogActionBar(
        confirmLabel: l10n.individualRebuy,
        confirmColor: AppColors.accentPrimary,
        confirmTextColor: AppColors.textInverse,
        autoDismiss: false,
        onConfirm: () {
          final rebuyAmount = parseDecimal(rebuyAmountController.text);
          if (rebuyAmount == null || rebuyAmount <= 0) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(l10n.individualPleaseEnterValidRebuy),
                backgroundColor: AppColors.accentDanger,
              ),
            );
            return;
          }
          if (widget.gameType == GameType.cash) {
            Navigator.pop(context, {
              'rebuyAmount': rebuyAmount,
              'newStack': rebuyAmount,
            });
          } else {
            final stackSize = parseDecimal(stackSizeController.text);
            if (stackSize == null || stackSize <= 0) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(l10n.individualPleaseEnterValidStack),
                  backgroundColor: AppColors.accentDanger,
                ),
              );
              return;
            }
            Navigator.pop(context, {
              'rebuyAmount': rebuyAmount,
              'newStack': stackSize,
            });
          }
        },
      ),
    );

    if (result != null) {
      final rebuyAmount = result['rebuyAmount'] as double;
      final newStack = result['newStack'] as double;

      setState(() {
        _currentStack = newStack;
        _initialStack = newStack;
        _totalBuyIn += rebuyAmount;

        _rebuys.add({
          'timestamp': DateTime.now().toIso8601String(),
          'amount': rebuyAmount,
          'stackSize': newStack,
        });

        _stackHistory.add({
          'timestamp': DateTime.now().toIso8601String(),
          'stackSize': newStack,
          'changeType': 'rebuy',
          'changeAmount': rebuyAmount,
        });
      });

      if (widget.sessionId != null) {
        try {
          await FirebaseService.addRebuyToSession(
            sessionId: widget.sessionId!,
            rebuyAmount: rebuyAmount,
            newStackSize: newStack,
            newTotalBuyIn: _totalBuyIn,
          );
        } catch (e) {
          debugPrint('Error saving rebuy: $e');
        }
        _mirrorTrackedMoney();
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.gameType == GameType.cash
                ? l10n.individualRebuyAddedSimple(rebuyAmount.toStringAsFixed(2))
                : l10n.individualRebuyAddedWithStack(rebuyAmount.toStringAsFixed(2), newStack.toStringAsFixed(0)),
          ),
          backgroundColor: AppColors.accentPrimary,
        ),
      );
    }
  }

  // ─── Build ───

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final screenWidth = MediaQuery.of(context).size.width;
    final profitLoss = _currentStack - _initialStack;
    final isProfit = _currentStack > _initialStack;

    return PopScope(
      canPop: !_isHubMode,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isHubMode) {
          _handleHubBackButton();
        }
      },
      child: Scaffold(
      backgroundColor: AppColors.bgPrimary,
      body: Stack(
        children: [
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Padding(
                    padding: const EdgeInsets.only(top: 16, bottom: 24),
                    child: Row(
                      children: [
                        if (_tracked) ...[
                          // Leave the screen; the session keeps running.
                          GestureDetector(
                            key: const ValueKey('tracked-back'),
                            onTap: () => Navigator.of(context).maybePop(),
                            behavior: HitTestBehavior.opaque,
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: const BoxDecoration(
                                color: AppColors.bgSurface,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.arrow_back,
                                  color: AppColors.textPrimary, size: 22),
                            ),
                          ),
                          const SizedBox(width: 12),
                        ],
                        // Stop / end-session button — self-contained 44px red
                        // stop badge (svg has its own red bg + white icon).
                        GestureDetector(
                          key: _backButtonKey,
                          onTap: _tracked
                              ? _endTracked
                              : (_isHubMode ? _handleHubBackButton : _goBackToHand),
                          behavior: HitTestBehavior.opaque,
                          child: SvgPicture.asset(
                            'assets/icons/card icons/stop.svg',
                            width: 44,
                            height: 44,
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Session name + timer
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.sessionName,
                                style: AppTypography.ibm(
                                  fontSize: 20,
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _formatDuration(_sessionDuration),
                                style: AppTypography.ibm(
                                  fontSize: 14,
                                  color: AppColors.accentPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Menu button — 3-dot menu in hub mode / cash game shows add-on directly in legacy.
                        // Matches canonical top-nav circle style (44px, bgSurface).
                        GestureDetector(
                          key: _dotsKey,
                          onTap: (_isHubMode || _tracked)
                              ? _showOptionsMenu
                              : (widget.gameType == GameType.cash
                                  ? _showAddOnDialog
                                  : _showOptionsMenu),
                          behavior: HitTestBehavior.opaque,
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: const BoxDecoration(
                              color: AppColors.bgSurface,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              (_isHubMode || _tracked)
                                  ? Icons.more_vert
                                  : Icons.add,
                              color: AppColors.textPrimary,
                              size: 22,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // BB Mode Toggle — flat inline row (no blinds when tracked)
                  if (!_tracked)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 20),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          l10n.individualBbMode,
                          style: AppTypography.ibm(
                            fontSize: 15,
                            color: Colors.white.withOpacity(0.8),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        AppToggle(
                          value: _showBBMode,
                          onChanged: (value) {
                            setState(() => _showBBMode = value);
                            _saveBBMode(value);
                          },
                        ),
                      ],
                    ),
                  ),

                  // Main Stack Card
                  Container(
                    key: _currentStackCardKey,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.bgSurface,
                      borderRadius: BorderRadius.circular(AppDecorations.radius18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              l10n.individualCurrentStackLabel,
                              style: AppTypography.ibm(
                                fontSize: 14,
                                color: Colors.white.withOpacity(0.5),
                              ),
                            ),
                            GestureDetector(
                              onTap: _showUpdateStackDialog,
                              child: Container(
                                key: _updateStackBtnKey,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: AppColors.accentPrimary.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(AppDecorations.buttonRadius),
                                  border: Border.all(
                                    color: AppColors.accentPrimary.withOpacity(0.3),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.edit, color: AppColors.accentPrimary, size: 14),
                                    const SizedBox(width: 4),
                                    Text(
                                      l10n.commonUpdate,
                                      style: AppTypography.ibm(
                                        color: AppColors.accentPrimary,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: TweenNumber(
                            value: _currentStack,
                            format: _formatStackValue,
                            style: AppTypography.grotesk(
                              fontSize: 42,
                              color: stackColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        // Flat inline P/L — no nested container
                        Row(
                          children: [
                            Text(
                              widget.gameType == GameType.cash
                                  ? '${profitLoss >= 0 ? '+' : '-'}${CurrencyService.formatCash(profitLoss.abs())}'
                                  : '${profitLoss >= 0 ? '+' : ''}${profitLoss.toStringAsFixed(0)}',
                              style: AppTypography.ibm(
                                fontSize: 17,
                                color: isProfit ? AppColors.accentPrimary : (profitLoss < 0 ? Colors.red : Colors.white),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '(${stackGrowthPercentage >= 0 ? '+' : ''}${stackGrowthPercentage.toStringAsFixed(1)}%)',
                              style: AppTypography.ibm(
                                fontSize: 14,
                                color: Colors.white.withOpacity(0.4),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  if (_easy && _pendingFlags.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    PendingFlagsCard(
                      flags: _pendingFlags,
                      onFinish: _finishFlag,
                      onDelete: _deleteFlag,
                    ),
                  ],

                  const SizedBox(height: 16),

                  // Stack Chart
                  if (_showStackCard)
                    _buildStackChartCard(),

                  if (_showStackCard)
                    const SizedBox(height: 16),

                  // Session Info (collapsible) — flat, no card wrapper
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GestureDetector(
                          onTap: () => setState(() => _statsExpanded = !_statsExpanded),
                          behavior: HitTestBehavior.opaque,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  l10n.individualSessionInfo,
                                  style: AppTypography.ibm(
                                    fontSize: 17,
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                AnimatedRotation(
                                  turns: _statsExpanded ? 0.5 : 0.0,
                                  duration: const Duration(milliseconds: 200),
                                  child: Icon(
                                    Icons.keyboard_arrow_down,
                                    color: Colors.white.withValues(alpha: 0.5),
                                    size: 24,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeInOut,
                          child: _statsExpanded
                              ? Column(
                                  children: [
                                    const SizedBox(height: 8),
                                    _buildStatRow(l10n.individualStartingStack, widget.gameType == GameType.cash
                                        ? CurrencyService.formatCash(widget.startingStack)
                                        : widget.startingStack.toStringAsFixed(0)),
                                    _buildDivider(),
                                    _buildStatRow(l10n.individualInitialBuyIn, CurrencyService.formatCash(widget.buyInAmount)),
                                    _buildDivider(),
                                    _buildStatRow(l10n.individualRebuys, '${_rebuys.length}'),
                                    _buildDivider(),
                                    _buildStatRow(l10n.individualTotalInvested, CurrencyService.formatCash(_totalBuyIn)),
                                    _buildDivider(),
                                    if (_tracked && _currentBigBlind > 0) ...[
                                      _buildStatRow(
                                          l10n.individualBlindsLabel,
                                          '${formatBlindValue(_currentSmallBlind)}/${formatBlindValue(_currentBigBlind)}'),
                                      _buildDivider(),
                                    ],
                                    if (!_tracked) ...[
                                      _buildClickableStatRow(l10n.individualBlindsLabel, '${formatBlindValue(_currentSmallBlind)}/${formatBlindValue(_currentBigBlind)}', _showUpdateBlindsDialog),
                                      _buildDivider(),
                                    ],
                                    _buildStatRow(l10n.individualHandsLogged, '$_handsLogged'),
                                  ],
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Log a Hand / Go Back to Hand Button
                  GestureDetector(
                    onTap: _goBackToHand,
                    child: Container(
                      key: _logHandBtnKey,
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      decoration: BoxDecoration(
                        color: (_tracked || (_isHubMode && _handsLogged == 0))
                            ? AppColors.accentPrimary
                            : AppColors.bgSurface,
                        borderRadius: BorderRadius.circular(AppDecorations.buttonRadius),
                        border: (_tracked || (_isHubMode && _handsLogged == 0))
                            ? null
                            : Border.all(color: Colors.white.withOpacity(0.1)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // Hub-mode "Log a Hand" is a clean text-only
                          // primary CTA — resume mode keeps the back arrow
                          // to signal returning to an active hand.
                          if (!(_tracked || (_isHubMode && _handsLogged == 0))) ...[
                            const Icon(
                              Icons.arrow_back,
                              color: Colors.white,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                          ],
                          Text(
                            (_tracked || (_isHubMode && _handsLogged == 0))
                                ? l10n.sessionDetailsLogAHand
                                : l10n.individualGoBackToHand,
                            style: AppTypography.ibm(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: (_tracked || (_isHubMode && _handsLogged == 0))
                                  ? Colors.black
                                  : Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (_tracked && _trackedHands.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    _buildTrackedHands(l10n),
                  ],

                  const SizedBox(height: 100),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
    );
  }

  Widget _buildDivider() {
    return Container(
      height: 1,
      color: Colors.white.withOpacity(0.1),
    );
  }

  String _chartFormatValue(double value) {
    if (widget.gameType == GameType.cash) {
      return CurrencyService.formatCash(value);
    }
    return value.toStringAsFixed(0);
  }

  Widget _buildStackChartCard() {
    final l10n = AppLocalizations.of(context);
    final history = _stackHistory;
    final hasData = _stackCardHasData;

    return Container(
      key: _stackChartKey,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.bgSurface,
        borderRadius: BorderRadius.circular(AppDecorations.radius18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.individualStackChart,
                style: AppTypography.ibm(
                  fontSize: 17,
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (hasData)
                GestureDetector(
                  onTap: () {
                    StackGrowthChartFullScreen.show(
                      context: context,
                      stackHistory: history,
                      completedHands: _completedHands,
                      handLookup: _chartHandLookup,
                      startingStack: widget.startingStack,
                      formatValue: _chartFormatValue,
                      profitLoss: _currentStack - _initialStack,
                      sessionName: widget.sessionName,
                      sessionDuration: _sessionDuration,
                      isCashGame: widget.gameType == GameType.cash,
                      resolutions: _resolutions,
                      onPendingTapped: _finishFlagsById,
                      showBigBlinds: _chartInBigBlinds,
                      bigBlindForHand: _bigBlindForHand,
                      fallbackBigBlind: _currentBigBlind,
                    );
                  },
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.fullscreen,
                      color: Colors.white.withValues(alpha: 0.6),
                      size: 18,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          // Chart
          if (hasData)
            StackGrowthChart(
              stackHistory: history,
              completedHands: _completedHands,
              handLookup: _chartHandLookup,
              startingStack: widget.startingStack,
              formatValue: _chartFormatValue,
              height: 200,
              selectedIndex: _selectedHandIndex,
              onDotTapped: (index) => setState(() => _selectedHandIndex = index),
              resolutions: _resolutions,
              onPendingTapped: _finishFlagsById,
              showBigBlinds: _chartInBigBlinds,
              bigBlindForHand: _bigBlindForHand,
              fallbackBigBlind: _currentBigBlind,
            )
          else
            SizedBox(
              height: 120,
              child: Center(
                child: Text(
                  l10n.individualCompleteHandToSee,
                  style: AppTypography.ibm(
                    fontSize: 14,
                    color: Colors.white.withValues(alpha: 0.4),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStatRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: AppTypography.ibm(
              fontSize: 15,
              color: Colors.white.withOpacity(0.5),
              fontWeight: FontWeight.w400,
            ),
          ),
          Text(
            value,
            style: AppTypography.ibm(
              fontSize: 15,
              color: AppColors.accentPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClickableStatRow(String label, String value, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: AppTypography.ibm(
                fontSize: 15,
                color: Colors.white.withOpacity(0.5),
                fontWeight: FontWeight.w400,
              ),
            ),
            Row(
              children: [
                Text(
                  value,
                  style: AppTypography.ibm(
                    fontSize: 15,
                    color: AppColors.accentPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Icons.edit,
                  color: AppColors.accentPrimary,
                  size: 14,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

}

/// One tappable row inside the session-details options dropdown
/// (`_showOptionsMenu`). Adds three layers of selection feedback that
/// the drawer previously lacked:
///
/// 1. **Press-in tint** — the row background lights while the finger is
///    down: `bgSurface` (or `accentDanger` @ 12%) fades in over 80ms.
/// 2. **Confirmation flash** — after tap-up, the tint stays visible for
///    ~140ms before the row's action runs (which typically closes the
///    menu). This is the beat that lets the user *see* which row they
///    picked, iOS-context-menu style.
/// 3. **Haptic tick** — `selectionClick` for normal actions,
///    `mediumImpact` for destructive ones (End Session).
class _MenuActionRow extends StatefulWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final Color labelColor;
  final VoidCallback onTap;
  final Key? rowKey;
  final bool destructive;

  const _MenuActionRow({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.labelColor,
    required this.onTap,
    this.rowKey,
    this.destructive = false,
  });

  @override
  State<_MenuActionRow> createState() => _MenuActionRowState();
}

class _MenuActionRowState extends State<_MenuActionRow> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (!mounted || _pressed == value) return;
    setState(() => _pressed = value);
  }

  Future<void> _handleTap() async {
    if (widget.destructive) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.selectionClick();
    }
    _setPressed(true);
    await Future<void>.delayed(const Duration(milliseconds: 140));
    if (!mounted) return;
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final activeFill = widget.destructive
        ? AppColors.accentDanger.withValues(alpha: 0.12)
        : Colors.white.withValues(alpha: 0.08);
    return GestureDetector(
      key: widget.rowKey,
      onTap: _handleTap,
      onTapDown: (_) => _setPressed(true),
      onTapCancel: () => _setPressed(false),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 80),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: _pressed ? activeFill : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        padding:
            const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Row(
          children: [
            Icon(widget.icon, color: widget.iconColor, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  widget.label,
                  style: AppTypography.ibm(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: widget.labelColor,
                    height: 1.44,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
