// Written by `stacship sdk`. Don't edit this file, because the next `stacship sdk` replaces it.
// dart format off
// ignore_for_file: type=lint

import 'table.dart';

/// A value of `order status`. It can be one that isn't listed here, when a later deploy added it.
extension type const OrderStatus(String value) implements String {
  static const open = OrderStatus('open');
  static const inProgress = OrderStatus('in progress');
  static const class_ = OrderStatus('class');
  static const length_ = OrderStatus('length');
  static const empty = OrderStatus('');
  static const x2nd = OrderStatus('2nd');
  static const itS5 = OrderStatus('it\'s \$5');
  static const grE = OrderStatus('Größe');
  static const empty_ = OrderStatus('日本');

  static const List<OrderStatus> values = [OrderStatus('open'), OrderStatus('in progress'), OrderStatus('class'), OrderStatus('length'), OrderStatus(''), OrderStatus('2nd'), OrderStatus('it\'s \$5'), OrderStatus('Größe'), OrderStatus('日本')];
}

/// A value of `color`. It can be one that isn't listed here, when a later deploy added it.
extension type const Color_(String value) implements String {
  static const red = Color_('red');

  static const List<Color_> values = [Color_('red')];
}

/// The columns of `Order Items`.
abstract final class OrderItemsTable {
  static const rows = DbTable<OrderItemsRow>('Order Items', OrderItemsRow.fromJson, key: ['menu_id', 'menu-id']);

  static const menuId = DbColumn<OrderItemsRow, int>('menu-id');
  static const menuId_ = DbColumn<OrderItemsRow, int>('menu_id');
  static const class_ = DbColumn<OrderItemsRow, String?>('class');
  static const hashCode_ = DbColumn<OrderItemsRow, int?>('hashCode');
  static const row_ = DbColumn<OrderItemsRow, String?>('row');
  static const json = DbColumn<OrderItemsRow, Object?>('json');
  static const x2ndName = DbColumn<OrderItemsRow, String?>('2nd name');
  static const itS5 = DbColumn<OrderItemsRow, String?>('it\'s \$5\\');
  static const column9 = DbColumn<OrderItemsRow, String?>('日本');

  /// A new row. What is left out gets its default, or stays empty.
  static NewRow<OrderItemsRow> row({
    required int menuId,
    required int menuId_,
    String? class_,
    int? hashCode_,
    String? row,
    Object? json,
    String? x2ndName,
    String? itS5,
    String? column9,
  }) => NewRow({
    'menu-id': menuId,
    'menu_id': menuId_,
    if (class_ != null) 'class': class_,
    if (hashCode_ != null) 'hashCode': hashCode_,
    if (row != null) 'row': row,
    if (json != null) 'json': json,
    if (x2ndName != null) '2nd name': x2ndName,
    if (itS5 != null) 'it\'s \$5\\': itS5,
    if (column9 != null) '日本': column9,
  });
}

/// A row of `Order Items`.
final class OrderItemsRow {
  const OrderItemsRow({
    required this.menuId,
    required this.menuId_,
    required this.class_,
    required this.hashCode_,
    required this.row,
    required this.json,
    required this.x2ndName,
    required this.itS5,
    required this.column9,
  });

  factory OrderItemsRow.fromJson(Map<String, dynamic> json) => OrderItemsRow(
    menuId: json['menu-id'] as int,
    menuId_: json['menu_id'] as int,
    class_: json['class'] as String?,
    hashCode_: json['hashCode'] as int?,
    row: json['row'] as String?,
    json: json['json'],
    x2ndName: json['2nd name'] as String?,
    itS5: json['it\'s \$5\\'] as String?,
    column9: json['日本'] as String?,
  );

  /// `bigint`
  final int menuId;
  final int menuId_;
  final String? class_;
  final int? hashCode_;
  final String? row;
  final Object? json;
  final String? x2ndName;
  final String? itS5;
  final String? column9;
}

/// The columns of `data`.
abstract final class DataTable {
  static const rows = DbTable<DataRow_>('data', DataRow_.fromJson, key: ['id']);

  static const id = DbColumn<DataRow_, int>('id');

  /// A new row. What is left out gets its default, or stays empty.
  static NewRow<DataRow_> row({
    required int id,
  }) => NewRow({
    'id': id,
  });
}

/// A row of `data`.
final class DataRow_ {
  const DataRow_({
    required this.id,
  });

  factory DataRow_.fromJson(Map<String, dynamic> json) => DataRow_(
    id: json['id'] as int,
  );

  final int id;
}

/// The columns of `db`.
abstract final class DbTable_ {
  static const rows = DbTable<DbRow>('db', DbRow.fromJson, key: ['id']);

  static const id = DbColumn<DbRow, int>('id');

  /// A new row. What is left out gets its default, or stays empty.
  static NewRow<DbRow> row({
    required int id,
  }) => NewRow({
    'id': id,
  });
}

/// A row of `db`.
final class DbRow {
  const DbRow({
    required this.id,
  });

  factory DbRow.fromJson(Map<String, dynamic> json) => DbRow(
    id: json['id'] as int,
  );

  final int id;
}

/// The columns of `menu_totals`.
abstract final class MenuTotalsTable {
  static const rows = DbTable<MenuTotalsRow>('menu_totals', MenuTotalsRow.fromJson, key: []);

  static const status = DbColumn<MenuTotalsRow, OrderStatus?>('status');
  static const total = DbColumn<MenuTotalsRow, num?>('total');
}

/// A row of `menu_totals`.
final class MenuTotalsRow {
  const MenuTotalsRow({
    required this.status,
    required this.total,
  });

  factory MenuTotalsRow.fromJson(Map<String, dynamic> json) => MenuTotalsRow(
    status: json['status'] as OrderStatus?,
    total: json['total'] as num?,
  );

  final OrderStatus? status;

  /// `numeric`
  final num? total;
}

/// The columns of `menus`.
/// What people can order
/// Every day
abstract final class MenusTable {
  static const rows = DbTable<MenusRow>('menus', MenusRow.fromJson, key: ['id']);

  static const id = DbColumn<MenusRow, int>('id');
  static const title = DbColumn<MenusRow, String>('title');
  static const status = DbColumn<MenusRow, OrderStatus>('status');
  static const history = DbColumn<MenusRow, List<OrderStatus>?>('history');
  static const color = DbColumn<MenusRow, Color_?>('color');
  static const amount = DbColumn<MenusRow, int>('amount');
  static const price = DbColumn<MenusRow, num>('price');
  static const tax = DbColumn<MenusRow, num?>('tax');
  static const rate = DbColumn<MenusRow, double?>('rate');
  static const rates = DbColumn<MenusRow, List<double>>('rates');
  static const paid = DbColumn<MenusRow, bool>('paid');
  static const tags = DbColumn<MenusRow, List<String>>('tags');
  static const grid = DbColumn<MenusRow, Object?>('grid');
  static const place = DbColumn<MenusRow, Object?>('place');
  static const details = DbColumn<MenusRow, Object?>('details');
  static const notes = DbColumn<MenusRow, List<Object?>?>('notes');
  static const due = DbColumn<MenusRow, String?>('due');
  static const createdAt = DbColumn<MenusRow, DateTime>('created_at');
  static const item = DbColumn<MenusRow, List<DateTime>>('item');
  static const seenAt = DbColumn<MenusRow, DateTime?>('seen_at');

  /// A new row. What is left out gets its default, or stays empty.
  static NewRow<MenusRow> row({
    required String title,
    OrderStatus? status,
    List<OrderStatus>? history,
    Color_? color,
    required int amount,
    required num price,
    double? rate,
    List<double>? rates,
    bool? paid,
    required List<String> tags,
    Object? grid,
    Object? place,
    required Object? details,
    List<Object?>? notes,
    String? due,
    DateTime? createdAt,
    List<DateTime>? item,
    DateTime? seenAt,
  }) => NewRow({
    'title': title,
    if (status != null) 'status': status,
    if (history != null) 'history': history,
    if (color != null) 'color': color,
    'amount': amount,
    'price': price,
    if (rate != null) 'rate': rate,
    if (rates != null) 'rates': rates,
    if (paid != null) 'paid': paid,
    'tags': tags,
    if (grid != null) 'grid': grid,
    if (place != null) 'place': place,
    'details': details,
    if (notes != null) 'notes': notes,
    if (due != null) 'due': due,
    if (createdAt != null) 'created_at': createdAt.toUtc().toIso8601String(),
    if (item != null) 'item': [for (final _item in item) _item.toUtc().toIso8601String()],
    if (seenAt != null) 'seen_at': seenAt.toUtc().toIso8601String(),
  });
}

/// A row of `menus`.
final class MenusRow {
  const MenusRow({
    required this.id,
    required this.title,
    required this.status,
    required this.history,
    required this.color,
    required this.amount,
    required this.price,
    required this.tax,
    required this.rate,
    required this.rates,
    required this.paid,
    required this.tags,
    required this.grid,
    required this.place,
    required this.details,
    required this.notes,
    required this.due,
    required this.createdAt,
    required this.item,
    required this.seenAt,
  });

  factory MenusRow.fromJson(Map<String, dynamic> json) => MenusRow(
    id: json['id'] as int,
    title: json['title'] as String,
    status: json['status'] as OrderStatus,
    history: json['history'] == null ? null : [for (final _item in json['history'] as List) _item as OrderStatus],
    color: json['color'] as Color_?,
    amount: json['amount'] as int,
    price: json['price'] as num,
    tax: json['tax'] as num?,
    rate: json['rate'] == null ? null : (json['rate'] as num).toDouble(),
    rates: [for (final _item in json['rates'] as List) (_item as num).toDouble()],
    paid: json['paid'] as bool,
    tags: [for (final _item in json['tags'] as List) _item as String],
    grid: json['grid'],
    place: json['place'],
    details: json['details'],
    notes: json['notes'] == null ? null : [for (final _item in json['notes'] as List) _item],
    due: json['due'] as String?,
    createdAt: DateTime.parse(json['created_at'] as String),
    item: [for (final _item in json['item'] as List) DateTime.parse(_item as String)],
    seenAt: json['seen_at'] == null ? null : DateTime.parse(json['seen_at'] as String),
  );

  /// `bigint`
  final int id;
  final String title;
  final OrderStatus status;
  final List<OrderStatus>? history;
  final Color_? color;

  /// `positive`
  final int amount;

  /// `numeric(8,2)`
  final num price;

  /// `numeric`
  final num? tax;

  /// `real`
  final double? rate;

  /// `double precision[]`
  final List<double> rates;
  final bool paid;

  /// `text[]`
  final List<String> tags;

  /// `integer[]`
  final Object? grid;

  /// `place`
  final Object? place;
  final Object? details;

  /// `json[]`
  final List<Object?>? notes;

  /// `date`
  /// The last day */ `$x`
  /// } broken
  final String? due;

  /// `timestamp with time zone`
  final DateTime createdAt;

  /// `timestamp with time zone[]`
  final List<DateTime> item;

  /// `timestamp with time zone`
  final DateTime? seenAt;
}

/// The columns of `order_items`.
abstract final class OrderItemsTable_ {
  static const rows = DbTable<OrderItemsRow_>('order_items', OrderItemsRow_.fromJson, key: ['id']);

  static const id = DbColumn<OrderItemsRow_, String>('id');

  /// A new row. What is left out gets its default, or stays empty.
  static NewRow<OrderItemsRow_> row({
    String? id,
  }) => NewRow({
    if (id != null) 'id': id,
  });
}

/// A row of `order_items`.
final class OrderItemsRow_ {
  const OrderItemsRow_({
    required this.id,
  });

  factory OrderItemsRow_.fromJson(Map<String, dynamic> json) => OrderItemsRow_(
    id: json['id'] as String,
  );

  /// `uuid`
  final String id;
}
