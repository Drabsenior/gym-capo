import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/state/loadable.dart';
import '../data/scan.dart';
import '../data/scan_repository.dart';

/// "What's this machine?" for one photo.
class EquipmentScanCubit extends Cubit<Loadable<EquipmentScan>> {
  EquipmentScanCubit(this._repo, this.photoPath) : super(const Loadable());

  final ScanRepository _repo;
  final String photoPath;

  Future<void> scan() async {
    emit(state.reloading());
    try {
      final result = await _repo.scanEquipment(photoPath);
      if (!isClosed) emit(state.loaded(result));
    } on ApiException catch (e) {
      if (!isClosed) emit(state.failed(e));
    }
  }

  /// The user says which machine it is (from "maybe" or the full list).
  Future<String?> choose(String key) async {
    final current = state.data;
    if (current == null) return null;
    try {
      final detail = await _repo.equipment(key);
      if (!isClosed) emit(state.loaded(current.chose(detail)));
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  Future<List<EquipmentBrief>> everything() => _repo.equipmentList();
}
