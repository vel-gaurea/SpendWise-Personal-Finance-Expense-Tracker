import 'package:material_ui/material_ui.dart';
import 'package:rive/rive.dart' as rive;

/// Visual mood state for [LoginMascot].
enum MascotMood { neutral, happy, sad }

/// Interactive bear mascot for auth screens powered by Rive (`login_bear.riv`).
class LoginMascot extends StatefulWidget {
  const LoginMascot({
    super.key,
    required this.isLooking,
    required this.isHandsUp,
    required this.lookProgress,
    this.mood = MascotMood.neutral,
    this.reactionTick = 0,
    this.height = 280,
  });

  final bool isLooking;
  final bool isHandsUp;

  /// Normalized horizontal gaze position in `0.0..1.0`.
  final double lookProgress;
  final MascotMood mood;

  /// Incremented by the parent to re-trigger mood reactions reliably.
  final int reactionTick;
  final double height;

  @override
  State<LoginMascot> createState() => _LoginMascotState();
}

class _LoginMascotState extends State<LoginMascot> {
  static const _assetPath = 'assets/animations/login_bear.riv';

  rive.FileLoader? _fileLoader;
  bool _riveUnavailable = false;

  rive.BooleanInput? _isChecking;
  rive.BooleanInput? _isHandsUp;
  rive.NumberInput? _numLook;
  rive.TriggerInput? _trigSuccess;
  rive.TriggerInput? _trigFail;

  @override
  void initState() {
    super.initState();
    try {
      _fileLoader = rive.FileLoader.fromAsset(
        _assetPath,
        riveFactory: rive.Factory.flutter,
      );
    } catch (_) {
      _riveUnavailable = true;
    }
  }

  @override
  void didUpdateWidget(covariant LoginMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncRiveInputs(oldWidget);
  }

  void _bindInputs(rive.RiveWidgetController controller) {
    final sm = controller.stateMachine;
    // ignore: deprecated_member_use
    _isChecking = sm.boolean('isChecking');
    // ignore: deprecated_member_use
    _isHandsUp = sm.boolean('isHandsUp');
    // ignore: deprecated_member_use
    _numLook = sm.number('numLook');
    // ignore: deprecated_member_use
    _trigSuccess = sm.trigger('trigSuccess');
    // ignore: deprecated_member_use
    _trigFail = sm.trigger('trigFail');
    _applyCurrentState();
  }

  void _applyCurrentState() {
    _isChecking?.value = widget.isLooking && !widget.isHandsUp;
    _isHandsUp?.value = widget.isHandsUp;
    _numLook?.value = widget.lookProgress.clamp(0.0, 1.0) * 60.0;
  }

  void _syncRiveInputs(LoginMascot oldWidget) {
    _applyCurrentState();

    final moodTriggered =
        widget.mood != MascotMood.neutral &&
        (widget.mood != oldWidget.mood ||
            widget.reactionTick != oldWidget.reactionTick);
    if (moodTriggered) {
      if (widget.mood == MascotMood.happy) {
        _trigSuccess?.fire();
      } else if (widget.mood == MascotMood.sad) {
        _trigFail?.fire();
      }
    }
  }

  void _disposeInputs() {
    _isChecking?.dispose();
    _isHandsUp?.dispose();
    _numLook?.dispose();
    _trigSuccess?.dispose();
    _trigFail?.dispose();
    _isChecking = null;
    _isHandsUp = null;
    _numLook = null;
    _trigSuccess = null;
    _trigFail = null;
  }

  @override
  void dispose() {
    _disposeInputs();
    _fileLoader?.dispose();
    super.dispose();
  }

  Widget _buildPlaceholder(BuildContext context, {bool failed = false}) {
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: failed
          ? Center(
              child: Icon(
                Icons.account_balance_wallet_outlined,
                size: 56,
                color: Theme.of(context).colorScheme.primary,
              ),
            )
          : const SizedBox.shrink(),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_riveUnavailable || _fileLoader == null) {
      return _buildPlaceholder(context, failed: true);
    }

    return Semantics(
      label: 'SpendWise animated mascot',
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: ClipRect(
          child: OverflowBox(
            maxHeight: widget.height * 1.38,
            minHeight: widget.height * 1.38,
            alignment: const Alignment(0, -0.55),
            child: rive.RiveWidgetBuilder(
              fileLoader: _fileLoader!,
              stateMachineSelector: const rive.StateMachineNamed(
                'Login Machine',
              ),
              onLoaded: (loaded) => _bindInputs(loaded.controller),
              onFailed: (_, _) {
                if (mounted && !_riveUnavailable) {
                  setState(() => _riveUnavailable = true);
                }
              },
              builder: (context, state) => switch (state) {
                rive.RiveLoading() => _buildPlaceholder(context),
                rive.RiveFailed() => _buildPlaceholder(context, failed: true),
                rive.RiveLoaded() => rive.RiveWidget(
                  controller: state.controller,
                  fit: rive.Fit.contain,
                ),
              },
            ),
          ),
        ),
      ),
    );
  }
}
