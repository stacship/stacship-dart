import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:stacship/stacship.dart';
import 'package:test/test.dart';

final cases = jsonDecode(File('test/cases.json').readAsStringSync()) as Map<String, dynamic>;

typedef AnyRow = Map<String, dynamic>;
typedef AnyQuery = Query<AnyRow, AnyRow>;

/// Applies the steps of a case, such as `["eq", "id", 5]`, to a query.
AnyQuery build(StacShip app, String name, List<dynamic> steps) {
  final table = DbTable.named(name);
  DbColumn<AnyRow, Object?> column(Object? name) => table.column(name as String);

  return steps.cast<List<dynamic>>().fold(app.from(table), (query, step) {
    final [method as String, ...values] = step;
    if (method == 'select') return query.select([...values.map(column)]);
    if (method == 'limit') return query.limit(values.single as int);
    if (method == 'offset') return query.offset(values.single as int);
    if (method == 'count') return query.count();
    final own = column(values.first);
    if (method == 'order') {
      return query.order(
        own,
        desc: values.elementAtOrNull(1) == 'desc',
        nullsFirst: switch (values.elementAtOrNull(2)) {
          null => null,
          final nulls => nulls == 'first',
        },
      );
    }
    final value = values[1] as Object?;

    return query.where(switch (method) {
      'eq' => own.eq(value),
      'neq' => own.neq(value),
      'gt' => own.gt(value),
      'gte' => own.gte(value),
      'lt' => own.lt(value),
      'lte' => own.lte(value),
      'like' => own.like(value as String),
      'ilike' => own.ilike(value as String),
      'in' => own.isIn(value as List),
      'notIn' => own.notIn(value as List),
      _ => throw ArgumentError(method),
    });
  });
}

Future<StacShipError> failure(Future<Object?> work) async {
  try {
    await work;
  } on StacShipError catch (error) {
    return error;
  }
  throw TestFailure('It should have failed');
}

/// Wait until [done] says something that isn't null or false.
Future<T> until<T extends Object>(FutureOr<T?> Function() done, [String what = 'it', int seconds = 10]) async {
  final end = DateTime.now().add(Duration(seconds: seconds));
  while (DateTime.now().isBefore(end)) {
    final found = await done();
    if (found != null && found != false) return found;
    await pause(20);
  }
  throw TestFailure('Nothing after $seconds seconds: $what');
}

Future<void> pause(int ms) => Future.delayed(Duration(milliseconds: ms));

/// Keeps a session, for tests that change it or start the app again.
final class Kept implements SessionStore {
  final values = <String, String>{};
  bool works = true;

  @override
  Future<String?> read(String name) async => works ? values[name] : throw const FormatException('locked');

  @override
  Future<void> write(String name, String? value) async {
    if (!works) throw const FormatException('locked');
    value == null ? values.remove(name) : values[name] = value;
  }

  AnyRow get session => jsonDecode(values.values.single) as AnyRow;
  void change(AnyRow changes) => values[values.keys.single] = jsonEncode({...session, ...changes});
}
