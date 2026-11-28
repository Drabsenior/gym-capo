import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../data/exercise.dart';
import '../data/exercise_repository.dart';

class ExerciseLibraryState extends Equatable {
  const ExerciseLibraryState({
    this.query = '',
    this.category,
    this.categories = const [],
    this.items = const [],
    this.page = 0,
    this.hasMore = false,
    this.loading = true,
    this.loadingMore = false,
    this.error,
  });

  final String query;
  final String? category;
  final List<String> categories;
  final List<Exercise> items;
  final int page;
  final bool hasMore;
  final bool loading;
  final bool loadingMore;
  final String? error;

  ExerciseLibraryState copyWith({
    String? query,
    String? Function()? category,
    List<String>? categories,
    List<Exercise>? items,
    int? page,
    bool? hasMore,
    bool? loading,
    bool? loadingMore,
    String? Function()? error,
  }) => ExerciseLibraryState(
    query: query ?? this.query,
    // A function so "set to null" and "leave as is" can be told apart.
    category: category != null ? category() : this.category,
    categories: categories ?? this.categories,
    items: items ?? this.items,
    page: page ?? this.page,
    hasMore: hasMore ?? this.hasMore,
    loading: loading ?? this.loading,
    loadingMore: loadingMore ?? this.loadingMore,
    error: error != null ? error() : this.error,
  );

  @override
  List<Object?> get props => [
    query,
    category,
    categories,
    items,
    page,
    hasMore,
    loading,
    loadingMore,
    error,
  ];
}

/// Search, category filter and infinite scroll for the exercise library.
class ExerciseLibraryCubit extends Cubit<ExerciseLibraryState> {
  ExerciseLibraryCubit(
    this._repository, {
    this.debounce = const Duration(milliseconds: 300),
  }) : super(const ExerciseLibraryState());

  final ExerciseRepository _repository;
  final Duration debounce;
  Timer? _debounce;

  /// Bumped on every new search. A response that comes back for an older
  /// search is ignored, so fast typing can't show stale results.
  int _generation = 0;

  Future<void> init() async {
    try {
      final categories = await _repository.categories();
      if (!isClosed) emit(state.copyWith(categories: categories));
    } on ApiException {
      // The list still works without the chips.
    }
    await refresh();
  }

  /// Called on every keystroke; searches once typing pauses.
  void queryChanged(String query) {
    emit(state.copyWith(query: query));
    _debounce?.cancel();
    _debounce = Timer(debounce, refresh);
  }

  void categoryChanged(String? category) {
    emit(state.copyWith(category: () => category));
    refresh();
  }

  Future<void> refresh() async {
    final generation = ++_generation;
    emit(state.copyWith(loading: true, error: () => null));
    try {
      final page = await _repository.search(
        query: state.query,
        category: state.category,
      );
      if (isClosed || generation != _generation) return;
      emit(
        state.copyWith(
          items: page.items,
          page: page.page,
          hasMore: page.hasMore,
          loading: false,
        ),
      );
    } on ApiException catch (e) {
      if (isClosed || generation != _generation) return;
      emit(state.copyWith(loading: false, error: () => e.message));
    }
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.loading || state.loadingMore) return;
    final generation = _generation;
    emit(state.copyWith(loadingMore: true));
    try {
      final page = await _repository.search(
        query: state.query,
        category: state.category,
        page: state.page + 1,
      );
      if (isClosed || generation != _generation) return;
      emit(
        state.copyWith(
          items: [...state.items, ...page.items],
          page: page.page,
          hasMore: page.hasMore,
          loadingMore: false,
        ),
      );
    } on ApiException {
      if (!isClosed) emit(state.copyWith(loadingMore: false));
    }
  }

  @override
  Future<void> close() {
    _debounce?.cancel();
    return super.close();
  }
}
