import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/state/loadable.dart';
import '../data/review.dart';
import '../data/review_repository.dart';

/// One week's review, with week-by-week navigation.
class ReviewCubit extends Cubit<Loadable<WeeklyReview>> {
  ReviewCubit(this._repo) : super(const Loadable());

  final ReviewRepository _repo;

  Future<void> load({DateTime? day}) async {
    emit(state.reloading());
    try {
      final review = await _repo.week(day: day);
      if (!isClosed) emit(state.loaded(review));
    } on ApiException catch (e) {
      if (!isClosed) emit(state.failed(e));
    }
  }

  Future<void> previous() async {
    final r = state.data;
    if (r != null) await load(day: r.previousWeek);
  }

  Future<void> next() async {
    final next = state.data?.nextWeek;
    if (next != null) await load(day: next);
  }
}
