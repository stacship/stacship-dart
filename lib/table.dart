/// A table or view of the project, and how one of its rows is read.
final class DbTable<Row> {
  const DbTable(this.name, this.read, {this.key = const []});

  /// A table without a class for its rows. They stay JSON, and names aren't checked.
  static DbTable<Map<String, dynamic>> named(String name) => DbTable(name, (json) => json);

  final String name;
  final Row Function(Map<String, dynamic> json) read;

  /// The columns of the primary key.
  final List<String> key;

  /// A column by its name, for a table without a class.
  DbColumn<Row, T> column<T>(String name) => DbColumn(name);
}

/// A column of the table whose rows are `Row`, with values that are `T`.
final class DbColumn<Row, T> {
  const DbColumn(this.name);

  final String name;

  /// This column with a new value, for a change.
  Change<Row> to(T value) => Change(MapEntry(name, _encode(value)));

  /// Equal. `null` finds the empty ones.
  Filter<Row> eq(T value) => value == null ? Filter(name, 'is.null') : Filter(name, 'eq.${_text(value)}');

  /// Not equal. Empty ones aren't found, except that `null` finds all that aren't empty.
  Filter<Row> neq(T value) => value == null ? Filter(name, 'not.is.null') : Filter(name, 'neq.${_text(value)}');
  Filter<Row> gt(T value) => Filter(name, 'gt.${_text(value)}');
  Filter<Row> gte(T value) => Filter(name, 'gte.${_text(value)}');
  Filter<Row> lt(T value) => Filter(name, 'lt.${_text(value)}');
  Filter<Row> lte(T value) => Filter(name, 'lte.${_text(value)}');

  /// `*` stands for any text, as in `*soup*`.
  Filter<Row> like(String pattern) => Filter(name, 'like.$pattern');

  /// Like `like`, but small and capital letters are the same.
  Filter<Row> ilike(String pattern) => Filter(name, 'ilike.$pattern');

  /// One of these.
  Filter<Row> isIn(Iterable<T> values) => Filter(name, 'in.${_list(values)}');

  /// None of these.
  Filter<Row> notIn(Iterable<T> values) => Filter(name, 'not.in.${_list(values)}');

  static String _list(Iterable<Object?> values) =>
      '(${values.map((value) => '"${_text(value).replaceAllMapped(RegExp(r'["\\]'), (sign) => '\\${sign[0]}')}"').join(',')})';
}

/// What rows of a table have to be like. It comes from a column, as in `OrdersTable.status.eq(...)`.
final class Filter<Row> {
  const Filter(this.column, this.condition);

  final String column;

  /// As the API takes it, such as `eq.5`.
  final String condition;
}

/// A column with its new value.
extension type const Change<Row>(MapEntry<String, Object?> entry) implements MapEntry<String, Object?> {}

/// The JSON of a new row.
extension type const NewRow<Row>(Map<String, Object?> json) implements Map<String, Object?> {}

Object? _encode(Object? value) => switch (value) {
      DateTime() => value.toUtc().toIso8601String(),
      List() => [for (final item in value) _encode(item)],
      _ => value,
    };

String _text(Object? value) {
  if (value == null) throw ArgumentError('Only `eq` and `neq` can compare with null.');

  return '${_encode(value)}';
}
