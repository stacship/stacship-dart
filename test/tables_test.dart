import 'dart:convert';
import 'dart:io';

import 'written/table.dart';
import 'written/tables.dart';

void check(Object? found, Object? wanted) {
  if (jsonEncode(found) != jsonEncode(wanted)) throw StateError('$found instead of $wanted');
}

/// Reads rows that a real server sent, and writes new ones.
void main() {
  final answer = jsonDecode(File('test/menus.json').readAsStringSync()) as Map<String, dynamic>;
  final [lunch, dinner] = [
    for (final row in answer['data'] as List) MenusTable.rows.read(row as Map<String, dynamic>),
  ];

  final int id = lunch.id;
  final num price = dinner.price;
  final double? rate = lunch.rate;
  final DateTime createdAt = lunch.createdAt;
  final List<OrderStatus>? history = lunch.history;
  check([
    id,
    price,
    rate,
    lunch.rates,
    lunch.tags
  ], [
    1,
    9.5,
    1.0,
    [1.0, 2.5],
    ['a', 'b']
  ]);
  check(createdAt == DateTime.utc(2027, 1, 1, 10, 0, 0, 500), true);
  check(history, ['open', '2nd']);
  check([
    lunch.status == OrderStatus.open,
    lunch.grid,
    lunch.notes
  ], [
    true,
    [
      [1, 2],
      [3, 4]
    ],
    [1, null]
  ]);
  check([
    lunch.details,
    lunch.place,
    lunch.due
  ], [
    {'hot': true},
    {'street': 'Main St', 'number': 5},
    '2027-01-01'
  ]);
  check(lunch.item.single == DateTime.utc(2027, 1, 1, 10), true);
  check([dinner.history, dinner.rate, dinner.details, dinner.seenAt?.year], [null, null, null, null]);

  // A value that was added after the app was built...
  final known = switch (OrderStatus('later')) {
    OrderStatus.open => 'open',
    final other => 'unknown: $other',
  };
  check(known, 'unknown: later');
  check(OrderStatus.values.length, 9);

  check(
    MenusTable.row(title: 'Tea', amount: 1, price: 2, tags: [], details: null, seenAt: DateTime.utc(2027)),
    {
      'title': 'Tea',
      'amount': 1,
      'price': 2,
      'tags': <String>[],
      'details': null,
      'seen_at': '2027-01-01T00:00:00.000Z'
    },
  );
  final DbColumn<MenusRow, OrderStatus> status = MenusTable.status;
  final changes = Map.fromEntries([status.to(OrderStatus.x2nd), MenusTable.due.to(null)]);
  check(changes, {'status': '2nd', 'due': null});
  check([MenusTable.createdAt.to(DateTime.utc(2027)).value], ['2027-01-01T00:00:00.000Z']);
  check([
    OrderItemsTable.rows.name,
    OrderItemsTable.rows.key
  ], [
    'Order Items',
    ['menu_id', 'menu-id']
  ]);
  check(OrderItemsTable.row(menuId: 1, menuId_: 2, itS5: 'x'), {'menu-id': 1, 'menu_id': 2, "it's \$5\\": 'x'});
  print('Dart reads and writes the rows as they are');
}
