import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../design_system/components/app_text_field.dart';
import '../design_system/components/buttons/app_button.dart';
import '../design_system/components/tabs/animated_segmented_tabs.dart';
import '../design_system/constants/colors.dart';
import '../design_system/constants/spacing.dart';
import '../design_system/constants/typography.dart';
import '../l10n/app_localizations.dart';
import '../models/blind_level.dart';
import '../models/game_types.dart';
import '../models/poker_game_state.dart' show formatBlindValue;
import '../models/single_hand_setup.dart';
import '../services/analytics_service.dart';
import '../services/logger_service.dart';
import '../services/session_start_gate.dart';
import '../services/tracked_session_service.dart';
import '../utils/decimal_input.dart';
import '../utils/number_formatter.dart';
import '../utils/user_facing_error.dart';
import '../widgets/single_hand/v2/game_pill_sheet.dart';
import '../widgets/running_session_guard.dart';
import 'tracked_session_hub.dart';

/// "Track a session" setup: a name, Cash or Tournament, the buy-in (required),
/// the blinds (default = the last used; tournaments also a BB ante) and, for
/// tournaments, an optional starting stack in chips. No seats or players.
/// Start = now (D21, blinds added 2026-12-01).
class TrackedSessionSetupScreen extends StatefulWidget {
  const TrackedSessionSetupScreen({super.key});

  @override
  State<TrackedSessionSetupScreen> createState() =>
      _TrackedSessionSetupScreenState();
}

class _TrackedSessionSetupScreenState extends State<TrackedSessionSetupScreen>
    with SingleTickerProviderStateMixin {
  final _nameCtl = TextEditingController();
  final _buyInCtl = TextEditingController();
  final _stackCtl = TextEditingController();
  late final TabController _tabs = TabController(length: 2, vsync: this)
    ..addListener(() {
      if (!_tabs.indexIsChanging) _onGameTab();
    });
  bool _starting = false;

  /// Blinds table: only the blinds, ante and game type are used.
  final SingleHandSetup _blinds = SingleHandSetup();
  final Map<GameType, BlindLevel> _remembered = {};
  final Set<BlindLevel> _extras = {};

  @override
  void initState() {
    super.initState();
    _applyLevel(BlindLevel.defaultFor(GameType.cash));
    _loadLastUsed();
  }

  /// Default blinds = the last used ones (for their game type).
  Future<void> _loadLastUsed() async {
    try {
      final last = await SingleHandSetup.loadLastUsed();
      if (!mounted || last.smallBlind <= 0 || last.bigBlind <= 0) return;
      _remembered[last.gameType] = BlindLevel(last.smallBlind, last.bigBlind);
      if (last.gameType == _gameType) {
        setState(() {
          _applyLevel(_remembered[_gameType]!);
          _blinds.hasBBante = last.hasBBante;
        });
      }
    } catch (_) {}
  }

  void _applyLevel(BlindLevel l) {
    _blinds.gameType = _gameType;
    _blinds.smallBlind = l.sb;
    _blinds.bigBlind = l.bb;
    _extras.add(l);
  }

  BlindLevel get _level => BlindLevel(_blinds.smallBlind, _blinds.bigBlind);

  /// Cash <-> Tournament: each type keeps the blinds the player picked.
  void _onGameTab() {
    _remembered[_blinds.gameType] = _level;
    _applyLevel(_remembered[_gameType] ?? BlindLevel.defaultFor(_gameType));
    setState(() {});
  }

  String _blindsText(AppLocalizations l10n) {
    String c(double v) =>
        v >= 1000 ? formatCompactNumber(v) : formatBlindValue(v);
    final base = '${c(_blinds.smallBlind)}/${c(_blinds.bigBlind)}';
    return _gameType == GameType.tournament && _blinds.hasBBante
        ? '$base · ${l10n.singleHandBBAnte}'
        : base;
  }

  Future<void> _openBlinds() => GamePillSheet.show(
        context,
        setup: _blinds,
        extraLevels: _extras,
        title: AppLocalizations.of(context).singleHandBlinds,
        showPlayers: false,
        lockGameType: true,
        onGameType: (_) {},
        onBlinds: (l) => setState(() => _applyLevel(l)),
        onAnte: (v) => setState(() => _blinds.hasBBante = v),
        onPlayers: (_) {},
      );

  GameType get _gameType =>
      _tabs.index == 0 ? GameType.cash : GameType.tournament;

  double? get _buyIn {
    final v = parseDecimal(_buyInCtl.text);
    // 0 is valid (a freeroll); empty / negative is not.
    return (v != null && v >= 0) ? v : null;
  }

  bool get _ready => _buyIn != null && !_starting;

  @override
  void dispose() {
    _nameCtl.dispose();
    _buyInCtl.dispose();
    _stackCtl.dispose();
    _tabs.dispose();
    super.dispose();
  }

  String _defaultName(AppLocalizations l10n) {
    final kind =
        _gameType == GameType.cash ? l10n.setupCashGame : l10n.setupTournament;
    return '$kind · ${DateFormat.MMMd(l10n.localeName).format(DateTime.now())}';
  }

  Future<void> _start() async {
    if (!_ready) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _starting = true);
    try {
      if (!await RunningSessionGuard.ensureFree(context)) return;
      final name = _nameCtl.text.trim().isEmpty
          ? _defaultName(l10n)
          : _nameCtl.text.trim();
      final cash = _gameType == GameType.cash;
      final stack = _gameType == GameType.tournament
          ? parseDecimal(_stackCtl.text)
          : null;
      final session = await TrackedSessionService.start(
        name: name,
        gameType: _gameType,
        buyIn: _buyIn!,
        startingStack: (stack != null && stack > 0) ? stack : null,
        smallBlind: _blinds.smallBlind,
        bigBlind: _blinds.bigBlind,
        hasBBante: !cash && _blinds.hasBBante,
      );
      AnalyticsService.capture('tracked_session_started',
          {'game_type': _gameType.value});
      if (!mounted) return;
      TrackedSessionHub.replaceWithHub(Navigator.of(context), session);
    } on SessionAlreadyRunning catch (e) {
      // Another session started meanwhile: the service created nothing.
      if (mounted) await RunningSessionGuard.showBlocked(context, e.running);
    } catch (e) {
      LoggerService.log('Tracked session start failed: $e',
          level: LogLevel.WARNING);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(UserFacingError.message(e)),
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Widget _blindsRow(AppLocalizations l10n) => Row(
        key: const ValueKey('tracked-blinds-row'),
        children: [
          Text(l10n.singleHandBlinds, style: AppTypography.bodyMedium()),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: GamePill(text: _blindsText(l10n), onTap: _openBlinds),
            ),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cash = _gameType == GameType.cash;
    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      appBar: AppBar(
        backgroundColor: AppColors.bgPrimary,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
        title: Text(l10n.trackedSetupTitle,
            style: AppTypography.ibm(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppTextField(
                label: l10n.setupSessionName,
                hint: _defaultName(l10n),
                controller: _nameCtl,
                showClearButton: false,
              ),
              const SizedBox(height: AppSpacing.md),
              AnimatedSegmentedTabs(
                controller: _tabs,
                labels: [l10n.setupCashGame, l10n.setupTournament],
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: l10n.setupBuyInAmount,
                hint: l10n.setupEnterAmount,
                controller: _buyInCtl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [DecimalInputFormatter()],
                showClearButton: false,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: AppSpacing.md),
              _blindsRow(l10n),
              if (!cash) ...[
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  label: '${l10n.setupStartingStack} (${l10n.trackedOptional})',
                  hint: l10n.setupEnterChipStack,
                  controller: _stackCtl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [DecimalInputFormatter()],
                  showClearButton: false,
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              AppButton(
                label: l10n.setupStartSession,
                fullWidth: true,
                onTap: _ready ? _start : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
