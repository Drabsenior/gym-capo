import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../workout/data/workout.dart';
import '../../workout/data/workout_repository.dart';

class HistoryState extends Equatable {
  const HistoryState({
    this.items = const [],
    this.page = 0,
    this.hasMore = false,
    this.loading = true,
    this.error,
  });

  final List<Workout> items;
  final int page;
  final bool hasMore;
  final bool loading;
  final String? error;

  @override
  List<Object?> get props => [items, page, hasMore, loading, error];
}

class HistoryCubit extends Cubit<HistoryState> {
  HistoryCubit(this._repository) : super(const HistoryState());

  final WorkoutRepository _repository;

  Future<void> refresh() => _load(page: 1, append: false);

  Future<void> loadMore() async {
    if (state.hasMore && !state.loading) {
      await _load(page: state.page + 1, append: true);
    }
  }

  Future<void> _load({required int page, required bool append}) async {
    emit(
      HistoryState(
        items: state.items,
        page: state.page,
        hasMore: state.hasMore,
        loading: true,
      ),
    );
    try {
      final result = await _repository.history(page: page);
      if (isClosed) return;
      emit(
        HistoryState(
          items: append ? [...state.items, ...result.items] : result.items,
          page: result.page,
          hasMore: result.hasMore,
          loading: false,
        ),
      );
    } on ApiException catch (e) {
      if (!isClosed) {
        emit(
          HistoryState(
            items: state.items,
            page: state.page,
            hasMore: state.hasMore,
            loading: false,
            error: e.message,
          ),
        );
      }
    }
  }
}
