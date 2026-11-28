import 'package:equatable/equatable.dart';

import '../network/api_exception.dart';

/// State for a screen that shows data fetched from the API.
///
/// Keeps the last good [data] while reloading or after a failed refresh, so
/// a pull-to-refresh on bad Wi-Fi doesn't blank the screen.
class Loadable<T> extends Equatable {
  const Loadable({this.data, this.loading = false, this.error});

  final T? data;
  final bool loading;
  final ApiException? error;

  /// Nothing to show yet: first load still running.
  bool get isFirstLoad => data == null && loading;

  Loadable<T> reloading() => Loadable(data: data, loading: true);
  Loadable<T> loaded(T value) => Loadable(data: value);
  Loadable<T> failed(ApiException e) => Loadable(data: data, error: e);

  @override
  List<Object?> get props => [data, loading, error];
}
