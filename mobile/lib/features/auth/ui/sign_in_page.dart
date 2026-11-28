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

enum _Stage { phone, pin }

class SignInPage extends StatefulWidget {
  const SignInPage({super.key});

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  _Stage _stage = _Stage.phone;
  PhoneNumber _phone = const PhoneNumber(ethiopia);

  void _back() {
    if (_stage == _Stage.pin) {
      context.read<AuthFormCubit>().clearError();
      setState(() => _stage = _Stage.phone);
    } else {
      context.go(Routes.welcome);
    }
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
              if (error.fieldErrors.containsKey('phone')) {
                setState(() => _stage = _Stage.phone);
              } else if (error.fieldErrors.isEmpty) {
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

          return StageSwitcher(
            child: switch (_stage) {
              _Stage.phone => StepLayout(
                key: const ValueKey(_Stage.phone),
                emoji: '👋',
                title: 'Welcome back!',
                subtitle:
                    'Your number, please. We promise not to call during your nap.',
                progress: 0.5,
                onBack: _back,
                primaryLabel: 'Continue',
                onPrimary: _phone.isValid
                    ? () => setState(() => _stage = _Stage.pin)
                    : null,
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
                title: 'Enter your PIN',
                subtitle:
                    'The 6 digits only you (and hopefully not your gym buddy) know.',
                progress: 1,
                onBack: _back,
                child: PinEntry(
                  error: errors['pin'],
                  busy: cubit.isBusy,
                  onCompleted: (pin) =>
                      cubit.login(phone: _phone.e164, pin: pin),
                ),
              ),
            },
          );
        },
      ),
    );
  }
}
