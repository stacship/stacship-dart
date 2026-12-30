part of '../stacship.dart';

/// Some of the rows that match.
final class Rows<T> {
  const Rows(this.rows, {required this.hasMore, this.total});

  final List<T> rows;

  /// Whether there are rows after these.
  final bool hasMore;

  /// All rows that match. Only after `count()`.
  final int? total;
}

typedef _Sort = ({String column, bool down, bool nullsFirst});

const _parameters = ['select', 'order', 'limit', 'offset', 'count'];
final _plainName = RegExp(r'^\w+$');

/// Some names mean something else in an address, and some have a comma or a dot.
String _nameOf(String column) => _plainName.hasMatch(column) && !_parameters.contains(column)
    ? column
    : '"${column.replaceAllMapped(RegExp(r'["\\]'), (sign) => '\\${sign[0]}')}"';

/// What a query has so far.
final class _Steps {
  const _Steps({
    this.filters = const [],
    this.sorts = const [],
    this.columns,
    this.most,
    this.skipped,
    this.counts = false,
  });

  final List<(String, String)> filters;
  final List<_Sort> sorts;
  final String? columns;
  final int? most;
  final int? skipped;
  final bool counts;

  _Steps and({
    List<(String, String)>? filters,
    List<_Sort>? sorts,
    String? columns,
    int? most,
    int? skipped,
    bool? counts,
  }) =>
      _Steps(
        filters: filters ?? this.filters,
        sorts: sorts ?? this.sorts,
        columns: columns ?? this.columns,
        most: most ?? this.most,
        skipped: skipped ?? this.skipped,
        counts: counts ?? this.counts,
      );
}

/// Rows of a table, narrowed down step by step. Each step returns a new query, so one can be kept and used again.
///
/// `Row` is the table's class, and `Result` what is read: the same, or JSON after [select].
final class Query<Row, Result> {
  Query._(this._http, this._live, this._table, this._read, [this._steps = const _Steps()]);

  final _Http _http;
  final _Live _live;
  final DbTable<Row> _table;
  final Result Function(Map<String, dynamic> json) _read;
  final _Steps _steps;

  Query<Row, Result> _with(_Steps steps) => Query._(_http, _live, _table, _read, steps);

  /// Only rows like this. Each call narrows it down more.
  Query<Row, Result> where(Filter<Row> filter) =>
      _with(_steps.and(filters: [..._steps.filters, (_nameOf(filter.column), filter.condition)]));

  /// Only these columns, as JSON.
  Query<Row, Map<String, dynamic>> select(List<DbColumn<Row, Object?>> columns) {
    final names = columns.map((column) => _nameOf(column.name)).join(',');

    return Query._(_http, _live, _table, (json) => json, _steps.and(columns: names));
  }

  /// Sort by a column. A second call sorts those that are equal. Empty ones are last, or first with [desc].
  Query<Row, Result> order(DbColumn<Row, Object?> column, {bool desc = false, bool? nullsFirst}) => _with(
        _steps.and(sorts: [..._steps.sorts, (column: column.name, down: desc, nullsFirst: nullsFirst ?? desc)]),
      );

  /// 100 without it, 1,000 at most.
  Query<Row, Result> limit(int rows) => _with(_steps.and(most: rows));
  Query<Row, Result> offset(int rows) => _with(_steps.and(skipped: rows));

  /// Adds `total`. It reads all rows that match, so leave it out if you don't show it.
  Query<Row, Result> count() => _with(_steps.and(counts: true));

  /// The table with everything after it, as `GET /data/{table}` takes it.
  String _address([String? columns]) {
    final order = [
      for (final (:column, :down, :nullsFirst) in _steps.sorts)
        '${_nameOf(column)}.${down ? 'desc' : 'asc'}${nullsFirst == down ? '' : '.${nullsFirst ? 'nullsfirst' : 'nullslast'}'}',
    ];
    final parameters = [
      ..._steps.filters,
      if (columns ?? _steps.columns case final String columns) ('select', columns),
      if (order.isNotEmpty) ('order', order.join(',')),
      if (_steps.most case final int most) ('limit', '$most'),
      if (_steps.skipped case final int skipped) ('offset', '$skipped'),
      if (_steps.counts) ('count', 'true'),
    ];
    final text = [
      for (final (name, value) in parameters) '${Uri.encodeQueryComponent(name)}=${Uri.encodeQueryComponent(value)}',
    ].join('&');

    return '${Uri.encodeComponent(_table.name)}${text.isEmpty ? '' : '?$text'}';
  }

  /// Reads the rows. It ends with `cancelled` when [cancel] does.
  Future<Rows<Result>> get({Future<void>? cancel}) async {
    final answer = await _http.ask('/data/${_address()}', stop: _Stop(cancel));

    return Rows(
      _readAll(answer['data']),
      hasMore: answer['has_more'] as bool,
      total: answer['total'] as int?,
    );
  }

  /// The first row that matches, or null.
  Future<Result?> first() async => (await limit(1).get()).rows.firstOrNull;

  /// The rows that match now, and again after every change. The table has to be in `[live]` of `stacship.toml`.
  ///
  /// It connects again by itself. An error only comes when that wouldn't help, for example with a column that doesn't
  /// exist, and then the stream ends. Keep the stream in the widget's state: each one that is made in `build` starts
  /// from the beginning.
  Stream<List<Result>> live() => _live._list('rows', _address(), _steps.most ?? 100, _steps.sorts, _read);

  /// Add a row. Returns how many were added, which is 1.
  Future<int> insert(NewRow<Row> row) => _change('POST', row);

  /// Add several rows at once: all of them, or none.
  Future<int> insertAll(List<NewRow<Row>> rows) => _change('POST', rows);

  /// Change all rows that match. Needs a filter. Returns how many.
  Future<int> update(List<Change<Row>> changes) => _change('PATCH', Map.fromEntries(changes));

  /// Delete all rows that match. Needs a filter. Returns how many.
  Future<int> delete() => _change('DELETE');

  /// Makes a change return its rows instead of how many. Policies have to let the person read them.
  Returning<Row, Result> returning() => Returning._(this);

  Future<int> _change(String method, [Object? body]) async =>
      (await _http.ask('/data/${_address()}', method: method, body: body))['affected'] as int;

  Future<List<Result>> _changed(String method, [Object? body]) async =>
      _readAll((await _http.ask('/data/${_address(_steps.columns ?? '*')}', method: method, body: body))['data']);

  List<Result> _readAll(Object? rows) => [for (final row in rows as List) _read(row as Map<String, dynamic>)];
}

/// Changes that return their rows.
final class Returning<Row, Result> {
  const Returning._(this._query);

  final Query<Row, Result> _query;

  Future<Result> insert(NewRow<Row> row) async => (await _query._changed('POST', row)).single;
  Future<List<Result>> insertAll(List<NewRow<Row>> rows) => _query._changed('POST', rows);

  /// The rows as they are now.
  Future<List<Result>> update(List<Change<Row>> changes) => _query._changed('PATCH', Map.fromEntries(changes));

  /// The rows as they were.
  Future<List<Result>> delete() => _query._changed('DELETE');
}

/// How Postgres would sort two rows, for lists that change while they're shown.
int _compare(Map<String, dynamic> a, Map<String, dynamic> b, List<_Sort> sorts) {
  for (final (:column, :down, :nullsFirst) in sorts) {
    final Object? x = a[column], y = b[column];
    if (x == null && y == null) continue;
    if (x == null || y == null) return (x == null) == nullsFirst ? -1 : 1;
    final order = switch ((x, y)) {
      (final num x, final num y) => x.compareTo(y),
      (final bool x, final bool y) => (x ? 1 : 0) - (y ? 1 : 0),
      _ => '$x'.compareTo('$y'),
    };
    if (order != 0) return down ? -order : order;
  }

  return 0;
}
