import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/state/submit_cubit.dart';
import '../../../core/widgets/choice_card.dart';
import '../../../core/widgets/day_picker.dart';
import '../../../core/widgets/ruler_picker.dart';
import '../../../core/widgets/step_layout.dart';
import '../../auth/logic/auth_cubit.dart';
import '../../auth/logic/auth_state.dart';
import '../../auth/ui/stage_switcher.dart';
import '../data/profile.dart';
import '../logic/profile_form_cubit.dart';

enum _Step { sex, birthday, height, weight, goal, target, experience, days }

/// Which step owns each API field, so a server error can send the user
/// straight to the right question.
const _stepForField = {
  'sex': _Step.sex,
  'birth_date': _Step.birthday,
  'height_cm': _Step.height,
  'start_weight_kg': _Step.weight,
  'goal': _Step.goal,
  'target_weight_kg': _Step.target,
  'experience': _Step.experience,
  'training_days': _Step.days,
};

/// Onboarding when [initial] is null; "edit profile" when it is given.
class ProfileWizardPage extends StatefulWidget {
  const ProfileWizardPage({super.key, this.initial});

  final Profile? initial;

  @override
  State<ProfileWizardPage> createState() => _ProfileWizardPageState();
}

class _ProfileWizardPageState extends State<ProfileWizardPage> {
  late final DateTime _today;
  late final DateTime _latestBirthDate; // 16 years ago

  int _index = 0;
  Sex? _sex;
  late DateTime _birthDate;
  double _height = 170;
  double _weight = 70;
  Goal? _goal;
  double? _target;
  double? _targetDraft;
  ExperienceLevel? _experience;
  Set<int> _days = {1, 3, 5};

  bool get _isEditing => widget.initial != null;
  _Step get _step => _Step.values[_index];
  bool get _isLast => _index == _Step.values.length - 1;
  double get _floorKg => minHealthyWeightKg(_height).clamp(35, 200);

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _today = DateTime(now.year, now.month, now.day);
    _latestBirthDate = DateTime(now.year - 16, now.month, now.day);
    _birthDate = DateTime(now.year - 25, now.month, now.day);

    final p = widget.initial;
    if (p != null) {
      _sex = p.sex;
      _birthDate = p.birthDate.isAfter(_latestBirthDate)
          ? _latestBirthDate
          : p.birthDate;
      _height = p.heightCm;
      _weight = p.startWeightKg;
      _goal = p.goal;
      _target = p.targetWeightKg;
      _targetDraft = p.targetWeightKg;
      _experience = p.experience;
      _days = p.trainingDays.toSet();
    }
  }

  int get _age {
    var age = _today.year - _birthDate.year;
    final hadBirthday =
        _today.month > _birthDate.month ||
        (_today.month == _birthDate.month && _today.day >= _birthDate.day);
    if (!hadBirthday) age--;
    return age;
  }

  void _next() {
    if (_isLast) return _save();
    setState(() {
      _index++;
      if (_step == _Step.target) _targetDraft ??= _suggestTarget();
    });
  }

  void _back() {
    context.read<ProfileFormCubit>().clearError();
    if (_index > 0) {
      setState(() => _index--);
    } else if (_isEditing) {
      context.pop();
    }
  }

  /// Records a choice. In onboarding the wizard moves on by itself after a
  /// short pause, so a tap is all it takes.
  void _choose(VoidCallback update) {
    setState(update);
    context.read<ProfileFormCubit>().clearError();
    if (_isEditing) return;
    final from = _index;
    Future.delayed(const Duration(milliseconds: 280), () {
      if (mounted && _index == from) _next();
    });
  }

  double _suggestTarget() {
    final raw = switch (_goal) {
      Goal.loseFat => _weight - 5,
      Goal.buildMuscle => _weight + 3,
      _ => _weight,
    };
    return (raw * 2).round() / 2;
  }

  void _save() {
    context.read<ProfileFormCubit>().save(
      ProfileInput(
        sex: _sex!,
        birthDate: _birthDate,
        heightCm: _height,
        startWeightKg: _weight,
        targetWeightKg: _target,
        goal: _goal!,
        experience: _experience!,
        trainingDays: _days.toList()..sort(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _isEditing && _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: BlocConsumer<ProfileFormCubit, SubmitState<Profile>>(
        listener: (context, state) {
          switch (state) {
            case SubmitSuccess(:final value):
              // Updating the session makes the router move on from onboarding.
              context.read<AuthCubit>().profileSaved(value);
              if (_isEditing) context.pop();
            case SubmitFailure(:final error) when error.fieldErrors.isNotEmpty:
              final steps = error.fieldErrors.keys
                  .map((f) => _stepForField[f.split('.').first])
                  .nonNulls;
              if (steps.isNotEmpty) {
                setState(
                  () => _index = steps.map((s) => s.index).reduce(math.min),
                );
              }
            case SubmitFailure(:final error):
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(error.message)));
            default:
              break;
          }
        },
        builder: (context, state) => StageSwitcher(child: _buildStep(context)),
      ),
    );
  }

  Widget _buildStep(BuildContext context) {
    final cubit = context.read<ProfileFormCubit>();
    final theme = Theme.of(context);

    String? errorFor(String field) => cubit.fieldErrors.entries
        .where((e) => e.key.split('.').first == field)
        .map((e) => e.value)
        .firstOrNull;

    StepLayout layout({
      required String emoji,
      required String title,
      String? subtitle,
      required Widget child,
      String? field,
      bool canContinue = true,
      String? primaryLabel,
      VoidCallback? onPrimary,
      String? secondaryLabel,
      VoidCallback? onSecondary,
    }) {
      final error = field == null ? null : errorFor(field);
      return StepLayout(
        key: ValueKey(_step),
        emoji: emoji,
        title: title,
        subtitle: subtitle,
        progress: (_index + 1) / _Step.values.length,
        onBack: _index > 0 || _isEditing ? _back : null,
        actions: [
          if (_isEditing)
            TextButton(
              onPressed: cubit.isBusy ? null : _save,
              child: const Text('Save'),
            )
          else if (_index == 0)
            TextButton(
              onPressed: () => context.read<AuthCubit>().logout(),
              child: const Text('Not you?'),
            ),
        ],
        busy: cubit.isBusy,
        primaryLabel:
            primaryLabel ??
            (_isLast
                ? (_isEditing ? 'Save changes' : "Let's go 💪")
                : 'Continue'),
        onPrimary: canContinue ? (onPrimary ?? _next) : null,
        secondaryLabel: secondaryLabel,
        onSecondary: onSecondary,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: child),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  error,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: theme.colorScheme.error,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
      );
    }

    switch (_step) {
      case _Step.sex:
        final auth = context.read<AuthCubit>().state;
        final name = auth is AuthAuthenticated ? auth.user.firstName : null;
        return layout(
          emoji: '👋',
          title: name == null || _isEditing
              ? "Let's get to know you"
              : "Hey $name! Let's get to know you",
          subtitle: 'Only used for the calorie math. Science is nosy, sorry.',
          field: 'sex',
          canContinue: _sex != null,
          child: ListView(
            children: [
              for (final s in Sex.values)
                ChoiceCard(
                  emoji: s.emoji,
                  title: s.label,
                  selected: _sex == s,
                  onTap: () => _choose(() => _sex = s),
                ),
            ],
          ),
        );

      case _Step.birthday:
        return layout(
          emoji: '🎂',
          title: "When's your birthday?",
          subtitle: 'Scroll the wheels. We might celebrate with a birthday PR.',
          field: 'birth_date',
          child: ListView(
            children: [
              _BigNumber(value: '$_age', caption: 'years young'),
              const SizedBox(height: 12),
              SizedBox(
                height: 216,
                child: CupertinoTheme(
                  data: CupertinoThemeData(
                    brightness: theme.brightness,
                    textTheme: CupertinoTextThemeData(
                      dateTimePickerTextStyle: TextStyle(
                        fontFamily: 'Urbanist',
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                  child: CupertinoDatePicker(
                    mode: CupertinoDatePickerMode.date,
                    dateOrder: DatePickerDateOrder.dmy,
                    initialDateTime: _birthDate,
                    minimumDate: DateTime(_today.year - 100),
                    maximumDate: _latestBirthDate,
                    onDateTimeChanged: (d) => setState(() => _birthDate = d),
                  ),
                ),
              ),
            ],
          ),
        );

      case _Step.height:
        return layout(
          emoji: '📏',
          title: 'How tall are you?',
          subtitle: 'Drag the ruler. Stand up straight, we know you just did.',
          field: 'height_cm',
          child: ListView(
            children: [
              RulerPicker(
                min: 120,
                max: 220,
                step: 1,
                unit: 'cm',
                value: _height,
                onChanged: (v) => setState(() => _height = v),
              ),
              const SizedBox(height: 28),
              _Quip(switch (_height) {
                < 155 => 'Fun size. Pull-ups just got easier.',
                < 175 => 'Perfect fit for every machine in the gym.',
                < 190 => 'Tall enough to rack the bar without tiptoes.',
                _ => 'Mind the doorframes, champ.',
              }),
            ],
          ),
        );

      case _Step.weight:
        return layout(
          emoji: '⚖️',
          title: 'What do you weigh today?',
          subtitle:
              "Zero judgement. It's the 'before' in your before-and-after.",
          field: 'start_weight_kg',
          child: ListView(
            children: [
              RulerPicker(
                min: 35,
                max: 200,
                step: 0.5,
                unit: 'kg',
                value: _weight,
                onChanged: (v) => setState(() => _weight = v),
              ),
              const SizedBox(height: 28),
              const _Quip(
                "Just a starting number. We're here for the plot twist.",
              ),
            ],
          ),
        );

      case _Step.goal:
        return layout(
          emoji: '🎯',
          title: "What's the mission?",
          subtitle: 'Pick the one that gets you off the couch.',
          field: 'goal',
          canContinue: _goal != null,
          child: ListView(
            children: [
              for (final g in Goal.values)
                ChoiceCard(
                  emoji: g.emoji,
                  title: g.label,
                  subtitle: g.tagline,
                  selected: _goal == g,
                  onTap: () => _choose(() => _goal = g),
                ),
            ],
          ),
        );

      case _Step.target:
        final floor = _floorKg;
        final draft = math.max(_targetDraft ?? _weight, floor);
        final diff = draft - _weight;
        String kg(double v) => v.toStringAsFixed(v % 1 == 0 ? 0 : 1);
        return layout(
          emoji: '🏁',
          title: 'Got a target weight?',
          subtitle:
              'Optional. The ruler stops at a healthy weight for your '
              "height, because crash diets aren't our thing.",
          field: 'target_weight_kg',
          primaryLabel: 'Set target',
          onPrimary: () {
            _target = draft;
            _next();
          },
          secondaryLabel: 'No target for now',
          onSecondary: () {
            _target = null;
            _next();
          },
          child: ListView(
            children: [
              RulerPicker(
                min: floor,
                max: 200,
                step: 0.5,
                unit: 'kg',
                value: draft,
                onChanged: (v) => setState(() => _targetDraft = v),
              ),
              const SizedBox(height: 28),
              _Quip(switch (diff) {
                > -0.5 && < 0.5 => 'Holding steady. A classic power move.',
                < 0 => '${kg(-diff)} kg to go. One rep at a time.',
                _ => '+${kg(diff)} kg of pure gains incoming.',
              }),
            ],
          ),
        );

      case _Step.experience:
        return layout(
          emoji: '🧠',
          title: "How's your gym history?",
          subtitle: 'Honesty gets you better weights. Ego gets you sore.',
          field: 'experience',
          canContinue: _experience != null,
          child: ListView(
            children: [
              for (final e in ExperienceLevel.values)
                ChoiceCard(
                  emoji: e.emoji,
                  title: e.label,
                  subtitle: e.tagline,
                  selected: _experience == e,
                  onTap: () => _choose(() => _experience = e),
                ),
            ],
          ),
        );

      case _Step.days:
        return layout(
          emoji: '📅',
          title: 'Which days can you train?',
          subtitle:
              "Tap the days that usually work. Plans change, that's fine.",
          field: 'training_days',
          canContinue: _days.isNotEmpty,
          child: ListView(
            children: [
              DayPicker(
                selected: _days,
                onChanged: (d) {
                  cubit.clearError();
                  setState(() => _days = d);
                },
              ),
              const SizedBox(height: 32),
              _BigNumber(
                value: '${_days.length}',
                caption: _days.length == 1 ? 'day a week' : 'days a week',
              ),
              const SizedBox(height: 12),
              _Quip(switch (_days.length) {
                0 => "Pick at least one. Couch days don't count 😅",
                <= 2 => 'A gentle start. Consistency beats intensity.',
                <= 4 => 'The sweet spot. Your future self says thanks.',
                <= 6 => "Serious business. We'll make sure you rest too.",
                _ => "Every single day?! Respect. We'll still sneak in rest.",
              }),
            ],
          ),
        );
    }
  }
}

class _BigNumber extends StatelessWidget {
  const _BigNumber({required this.value, required this.caption});

  final String value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(
          value,
          style: theme.textTheme.displayLarge?.copyWith(
            color: theme.colorScheme.primary,
            height: 1,
          ),
        ),
        Text(caption, style: theme.textTheme.titleMedium),
      ],
    );
  }
}

/// A light-hearted line under an input.
class _Quip extends StatelessWidget {
  const _Quip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: Container(
        key: ValueKey(text),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(
          color: theme.colorScheme.tertiary.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleSmall,
        ),
      ),
    );
  }
}
