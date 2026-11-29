import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../exercises/data/exercise.dart';
import '../data/routine.dart';
import '../data/routine_repository.dart';

enum ImportStage { input, working, draft, saved }

class ImportState extends Equatable {
  const ImportState({
    this.stage = ImportStage.input,
    this.draft,
    this.error,
    this.saved,
    this.saving = false,
  });

  final ImportStage stage;
  final ImportDraft? draft;
  final ApiException? error;
  final Routine? saved;
  final bool saving;

  /// The server couldn't read the post and wants its caption pasted.
  bool get needsCaption => error?.fieldErrors.containsKey('caption') ?? false;

  ImportState copyWith({
    ImportStage? stage,
    ImportDraft? draft,
    ApiException? error,
    Routine? saved,
    bool? saving,
  }) => ImportState(
    stage: stage ?? this.stage,
    draft: draft ?? this.draft,
    error: error,
    saved: saved ?? this.saved,
    saving: saving ?? this.saving,
  );

  @override
  List<Object?> get props => [stage, draft, error, saved, saving];
}

/// A video → a draft the user checks → a saved routine.
class ImportCubit extends Cubit<ImportState> {
  ImportCubit(this._repo) : super(const ImportState());

  final RoutineRepository _repo;

  Future<void> fromLink(String url, {String? caption}) =>
      _make(() => _repo.importLink(url.trim(), caption: caption));

  Future<void> fromVideo(String path) => _make(() => _repo.importVideo(path));

  Future<void> _make(Future<ImportDraft> Function() call) async {
    emit(const ImportState(stage: ImportStage.working));
    try {
      final draft = await call();
      if (!isClosed) {
        emit(ImportState(stage: ImportStage.draft, draft: draft));
      }
    } on ApiException catch (e) {
      if (!isClosed) emit(ImportState(error: e));
    }
  }

  void rename(String title) => _edit((d) => d.copyWith(title: title));

  void setSets(int i, int sets) =>
      _line(i, (l) => l.copyWith(sets: sets.clamp(1, 10)));

  void setReps(int i, String reps) => _line(i, (l) => l.copyWith(reps: reps));

  void choose(int i, Exercise exercise) =>
      _line(i, (l) => l.copyWith(exercise: exercise));

  void remove(int i) =>
      _edit((d) => d.copyWith(lines: [...d.lines]..removeAt(i)));

  void _line(int i, DraftLine Function(DraftLine) edit) => _edit((d) {
    final lines = [...d.lines];
    lines[i] = edit(lines[i]);
    return d.copyWith(lines: lines);
  });

  void _edit(ImportDraft Function(ImportDraft) edit) {
    final d = state.draft;
    if (d != null) emit(state.copyWith(draft: edit(d)));
  }

  void startOver() => emit(const ImportState());

  /// Saves the checked draft; null when done, else what's wrong.
  Future<String?> save() async {
    final d = state.draft;
    if (d == null) return null;
    if (d.lines.isEmpty) return 'Keep at least one exercise.';
    final missing = d.lines.where((l) => l.exercise == null).firstOrNull;
    if (missing != null) {
      return 'Pick a library exercise for "${missing.name}".';
    }
    if (d.title.trim().isEmpty) return 'Give it a name.';

    emit(state.copyWith(saving: true));
    try {
      final routine = await _repo.save(d);
      if (!isClosed) {
        emit(state.copyWith(stage: ImportStage.saved, saved: routine));
      }
      return null;
    } on ApiException catch (e) {
      if (!isClosed) emit(state.copyWith(saving: false));
      return e.fieldErrors.values.firstOrNull ?? e.message;
    }
  }
}
