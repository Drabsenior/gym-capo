import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../data/trainer.dart';
import '../data/trainer_repository.dart';

enum ConnectStage { code, confirm, done }

class ConnectState extends Equatable {
  const ConnectState({
    this.stage = ConnectStage.code,
    this.code = '',
    this.trainerName,
    this.sharing = const Sharing(),
    this.busy = false,
    this.error,
    this.coaching,
  });

  final ConnectStage stage;

  /// The six characters after "CAPO-".
  final String code;
  final String? trainerName;

  /// Everything off until the member switches it on.
  final Sharing sharing;
  final bool busy;
  final String? error;
  final Coaching? coaching;

  ConnectState copyWith({
    ConnectStage? stage,
    String? code,
    String? trainerName,
    Sharing? sharing,
    bool? busy,
    String? error,
    bool clearError = false,
    Coaching? coaching,
  }) => ConnectState(
    stage: stage ?? this.stage,
    code: code ?? this.code,
    trainerName: trainerName ?? this.trainerName,
    sharing: sharing ?? this.sharing,
    busy: busy ?? this.busy,
    error: clearError ? null : (error ?? this.error),
    coaching: coaching ?? this.coaching,
  );

  @override
  List<Object?> get props => [
    stage,
    code,
    trainerName,
    sharing,
    busy,
    error,
    coaching,
  ];
}

/// Code → "Connect with Selam?" with what to share → connected. Nothing is
/// saved until the last tap.
class ConnectCubit extends Cubit<ConnectState> {
  ConnectCubit(this._repository) : super(const ConnectState());

  final TrainerRepository _repository;

  static const length = 6;
  static final _allowed = RegExp('[ABCDEFGHJKMNPQRSTUVWXYZ23456789]');

  /// Whatever was typed or pasted: "capo-7k2 q9m" keeps "7K2Q9M".
  void setCode(String input) {
    var chars = input.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
    if (chars.startsWith('CAPO')) chars = chars.substring(4);
    chars = chars.split('').where(_allowed.hasMatch).take(length).join();
    emit(state.copyWith(code: chars, clearError: true));
    if (chars.length == length) lookup();
  }

  Future<void> lookup() async {
    if (state.code.length != length || state.busy) return;
    emit(state.copyWith(busy: true, clearError: true));
    try {
      final name = await _repository.lookup('CAPO-${state.code}');
      emit(
        state.copyWith(
          busy: false,
          trainerName: name,
          stage: ConnectStage.confirm,
        ),
      );
    } on ApiException catch (e) {
      emit(
        state.copyWith(busy: false, error: e.fieldErrors['code'] ?? e.message),
      );
    }
  }

  void toggle({bool? workouts, bool? weight, bool? food}) => emit(
    state.copyWith(
      sharing: state.sharing.copyWith(
        workouts: workouts,
        weight: weight,
        food: food,
      ),
    ),
  );

  void back() => emit(const ConnectState());

  Future<void> connect() async {
    emit(state.copyWith(busy: true, clearError: true));
    try {
      final c = await _repository.connect('CAPO-${state.code}', state.sharing);
      emit(state.copyWith(busy: false, stage: ConnectStage.done, coaching: c));
    } on ApiException catch (e) {
      emit(
        state.copyWith(busy: false, error: e.fieldErrors['code'] ?? e.message),
      );
    }
  }
}
