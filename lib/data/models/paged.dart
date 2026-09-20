class Paged<T> {
  const Paged({
    required this.docs,
    required this.page,
    required this.limit,
    required this.totalDocs,
    required this.totalPages,
    required this.hasNextPage,
  });

  final List<T> docs;
  final int page;
  final int limit;
  final int totalDocs;
  final int totalPages;
  final bool hasNextPage;

  factory Paged.fromJson(
    Map<String, dynamic> j,
    T Function(Map<String, dynamic>) parse,
  ) {
    final docs = [
      for (final d in j['docs'] as List? ?? const [])
        parse(d as Map<String, dynamic>),
    ];
    return Paged(
      docs: docs,
      page: (j['page'] as num?)?.toInt() ?? 1,
      limit: (j['limit'] as num?)?.toInt() ?? docs.length,
      totalDocs: (j['totalDocs'] as num?)?.toInt() ?? docs.length,
      totalPages: (j['totalPages'] as num?)?.toInt() ?? 1,
      hasNextPage: j['hasNextPage'] as bool? ?? false,
    );
  }
}
