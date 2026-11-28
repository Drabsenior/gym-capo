import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/format/format.dart';
import '../../../core/network/api_exception.dart';
import '../../progress/data/progress.dart';
import '../../progress/data/progress_repository.dart';

class CalendarState extends Equatable {
  const CalendarState({
    required this.month,
    required this.selected,
    this.data,
    this.loading = false,
    this.error,
  });

  /// First day of the month on screen.
  final DateTime month;
  final DateTime selected;

  /// The month's data, once loaded. Only ever the data for [month].
  final CalendarMonth? data;
  final bool loading;
  final ApiException? error;

  CalendarDay? get selectedDay => data?.days[selected];

  CalendarState copyWith({
    DateTime? month,
    DateTime? selected,
    CalendarMonth? Function()? data,
    bool? loading,
    ApiException? Function()? error,
  }) => CalendarState(
    month: month ?? this.month,
    selected: selected ?? this.selected,
    data: data != null ? data() : this.data,
    loading: loading ?? this.loading,
    error: error != null ? error() : this.error,
  );

  @override
  List<Object?> get props => [month, selected, data, loading, error];
}

class CalendarCubit extends Cubit<CalendarState> {
  CalendarCubit(this._repo, {DateTime? today})
    : _today = dateOnly(today ?? DateTime.now()),
      super(
        CalendarState(
          month: DateTime(
            (today ?? DateTime.now()).year,
            (today ?? DateTime.now()).month,
          ),
          selected: dateOnly(today ?? DateTime.now()),
        ),
      );

  final ProgressRepository _repo;
  final DateTime _today;

  DateTime get today => _today;

  Future<void> load() => _show(state.month);

  Future<void> next() =>
      _show(DateTime(state.month.year, state.month.month + 1));

  Future<void> previous() =>
      _show(DateTime(state.month.year, state.month.month - 1));

  void select(DateTime day) => emit(state.copyWith(selected: dateOnly(day)));

  Future<void> _show(DateTime month) async {
    final sameMonth = month == state.month;
    // Selecting today when coming back to this month, else the 1st.
    final selected = sameMonth
        ? state.selected
        : (month.year == _today.year && month.month == _today.month
              ? _today
              : month);
    emit(
      state.copyWith(
        month: month,
        selected: selected,
        data: sameMonth ? null : () => null,
        loading: true,
        error: () => null,
      ),
    );
    try {
      final data = await _repo.month(month);
      // Tapping ‹ › quickly: only the answer for the month on screen counts.
      if (!isClosed && state.month == month) {
        emit(state.copyWith(data: () => data, loading: false));
      }
    } on ApiException catch (e) {
      if (!isClosed && state.month == month) {
        emit(state.copyWith(loading: false, error: () => e));
      }
    }
  }
}
