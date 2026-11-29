import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/phone/phone_number.dart';
import '../../../core/routing/app_router.dart';
import '../../../core/state/submit_cubit.dart';
import '../../../core/widgets/phone_entry.dart';
import '../../../core/widgets/pin_entry.dart';
import '../../../core/widgets/step_layout.dart';
import '../data/user.dart';
import '../logic/auth_cubit.dart';
import '../logic/auth_form_cubit.dart';
import 'stage_switcher.dart';

enum _Stage { name, phone, pin, confirm }

class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  _Stage _stage = _Stage.name;
  final _name = TextEditingController();
  PhoneNumber _phone = const PhoneNumber(ethiopia);

  /// Signing up to coach clients rather than to train.
  bool _trainer = false;
  String? _firstPin;

  /// Set when the confirmation didn't match, shown back on the PIN step.
  String? _mismatch;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _go(_Stage stage) => setState(() => _stage = stage);

  void _back() {
    context.read<AuthFormCubit>().clearError();
    switch (_stage) {
      case _Stage.name:
        context.go(Routes.welcome);
      case _Stage.phone:
        _go(_Stage.name);
      case _Stage.pin:
        _go(_Stage.phone);
      case _Stage.confirm:
        _go(_Stage.pin);
    }
  }

  void _confirm(String pin) {
    if (pin != _firstPin) {
      setState(() {
        _mismatch = "Those didn't match. Happens to the best of us. Try again.";
        _stage = _Stage.pin;
      });
      return;
    }
    context.read<AuthFormCubit>().register(
      name: _name.text.trim(),
      phone: _phone.e164,
      pin: pin,
      trainer: _trainer,
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: BlocConsumer<AuthFormCubit, SubmitState<User>>(
        listener: (context, state) {
          switch (state) {
            case SubmitSuccess(:final value):
              context.read<AuthCubit>().signedIn(value);
            case SubmitFailure(:final error):
              // Send the user back to the step that has the problem.
              final fields = error.fieldErrors;
              if (fields.containsKey('name')) {
                _go(_Stage.name);
              } else if (fields.containsKey('phone')) {
                _go(_Stage.phone);
              } else if (fields.containsKey('pin')) {
                _go(_Stage.pin);
              } else {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(error.message)));
              }
            default:
              break;
          }
        },
        builder: (context, state) {
          final cubit = context.read<AuthFormCubit>();
          final errors = cubit.fieldErrors;
          final nameOk = _name.text.trim().isNotEmpty;

          return StageSwitcher(
            child: switch (_stage) {
              _Stage.name => StepLayout(
                key: const ValueKey(_Stage.name),
                emoji: '🙌',
                title: 'First things first',
                subtitle: _trainer
                    ? 'What do your clients call you? (Besides "please, one more set".)'
                    : 'What should your coach shout during the last rep?',
                progress: 0.25,
                onBack: _back,
                primaryLabel: 'Continue',
                onPrimary: nameOk ? () => _go(_Stage.phone) : null,
                child: Column(
                  children: [
                    TextField(
                      key: const Key('signup_name'),
                      controller: _name,
                      autofocus: true,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      style: Theme.of(context).textTheme.headlineSmall,
                      decoration: InputDecoration(
                        hintText: 'Your name',
                        errorText: errors['name'],
                      ),
                      onChanged: (_) {
                        cubit.clearError();
                        setState(() {});
                      },
                      onSubmitted: (_) {
                        if (_name.text.trim().isNotEmpty) _go(_Stage.phone);
                      },
                    ),
                    const SizedBox(height: 20),
                    SegmentedButton<bool>(
                      key: const Key('signup_role'),
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: false, label: Text('🏋️ I train')),
                        ButtonSegment(
                          value: true,
                          label: Text('📋 I coach people'),
                        ),
                      ],
                      selected: {_trainer},
                      onSelectionChanged: (v) =>
                          setState(() => _trainer = v.first),
                    ),
                  ],
                ),
              ),
              _Stage.phone => StepLayout(
                key: const ValueKey(_Stage.phone),
                emoji: '📱',
                title: "What's your number?",
                subtitle:
                    "It's how you'll sign in. No spam, no 5 a.m. motivational texts.",
                progress: 0.5,
                onBack: _back,
                primaryLabel: 'Continue',
                onPrimary: _phone.isValid ? () => _go(_Stage.pin) : null,
                child: PhoneEntry(
                  value: _phone,
                  error: errors['phone'],
                  onChanged: (p) {
                    cubit.clearError();
                    setState(() => _phone = p);
                  },
                ),
              ),
              _Stage.pin => StepLayout(
                key: const ValueKey(_Stage.pin),
                emoji: '🔐',
                title: 'Create a 6-digit PIN',
                subtitle:
                    'Not your birthday. Not 123456. Your gym buddy is watching.',
                progress: 0.75,
                onBack: _back,
                child: PinEntry(
                  error: _mismatch ?? errors['pin'],
                  onCompleted: (pin) {
                    cubit.clearError();
                    setState(() {
                      _firstPin = pin;
                      _mismatch = null;
                      _stage = _Stage.confirm;
                    });
                  },
                ),
              ),
              _Stage.confirm => StepLayout(
                key: const ValueKey(_Stage.confirm),
                emoji: '🔁',
                title: 'Type it once more',
                subtitle: 'Just making sure your thumbs agree with each other.',
                progress: 1,
                onBack: _back,
                child: PinEntry(busy: cubit.isBusy, onCompleted: _confirm),
              ),
            },
          );
        },
      ),
    );
  }
}
