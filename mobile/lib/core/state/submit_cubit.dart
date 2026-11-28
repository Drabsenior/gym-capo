import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../network/api_exception.dart';

/// The four moments of any form submission. `sealed` means these are the
/// only subclasses, so a `switch` over them is checked for completeness.
sealed class SubmitState<T> extends Equatable {
  const SubmitState();

  @override
  List<Object?> get props => [];
}

final class SubmitIdle<T> extends SubmitState<T> {
  const SubmitIdle();
}

final class SubmitInProgress<T> extends SubmitState<T> {
  const SubmitInProgress();
}

final class SubmitSuccess<T> extends SubmitState<T> {
  const SubmitSuccess(this.value);
  final T value;

  @override
  List<Object?> get props => [value];
}

final class SubmitFailure<T> extends SubmitState<T> {
  const SubmitFailure(this.error);
  final ApiException error;

  @override
  List<Object?> get props => [error];
}

/// Base for screens that send one thing to the API and wait for the answer.
abstract class SubmitCubit<T> extends Cubit<SubmitState<T>> {
  SubmitCubit() : super(SubmitIdle<T>());

  bool get isBusy => state is SubmitInProgress<T>;

  /// Field errors from the last failed attempt, for showing under inputs.
  Map<String, String> get fieldErrors => switch (state) {
    SubmitFailure<T>(:final error) => error.fieldErrors,
    _ => const {},
  };

  Future<void> run(Future<T> Function() call) async {
    if (isBusy) return; // ignore double taps
    emit(SubmitInProgress<T>());
    try {
      final value = await call();
      if (!isClosed) emit(SubmitSuccess<T>(value));
    } on ApiException catch (e) {
      if (!isClosed) emit(SubmitFailure<T>(e));
    }
  }

  /// Called when the user edits a field, so stale server errors disappear.
  void clearError() {
    if (state is SubmitFailure<T>) emit(SubmitIdle<T>());
  }
}
