import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/health_repository.dart';
import '../data/health_status.dart';

sealed class HealthState extends Equatable {
  const HealthState();

  @override
  List<Object?> get props => [];
}

final class HealthLoading extends HealthState {
  const HealthLoading();
}

final class HealthLoaded extends HealthState {
  const HealthLoaded(this.status);
  final HealthStatus status;

  @override
  List<Object?> get props => [status];
}

final class HealthUnreachable extends HealthState {
  const HealthUnreachable();
}

class HealthCubit extends Cubit<HealthState> {
  HealthCubit(this._repository) : super(const HealthLoading());

  final HealthRepository _repository;

  Future<void> load() async {
    emit(const HealthLoading());
    try {
      final status = await _repository.fetch();
      if (!isClosed) emit(HealthLoaded(status));
    } catch (_) {
      if (!isClosed) emit(const HealthUnreachable());
    }
  }
}
