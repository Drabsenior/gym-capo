/// One page of a Laravel paginated response.
class Page<T> {
  const Page(this.items, {required this.page, required this.hasMore});

  final List<T> items;
  final int page;
  final bool hasMore;

  factory Page.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) parse,
  ) {
    final meta = json['meta'] as Map<String, dynamic>;
    final page = meta['current_page'] as int;
    return Page(
      (json['data'] as List).cast<Map<String, dynamic>>().map(parse).toList(),
      page: page,
      hasMore: page < (meta['last_page'] as int),
    );
  }
}
