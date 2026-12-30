part of '../stacship.dart';

typedef _Event = ({String name, Map<String, dynamic> data});

/// One thing that someone watches.
final class _Watch {
  _Watch(this.kind, this.what, {required this.hear, required this.show, required this.forget, required this.fail});

  /// `rows`, `files`, `runs` or `jobs`.
  final String kind;

  /// The query, or the ID of the run or job.
  final String what;
  final void Function(_Event event) hear;

  /// All events that came together were heard.
  final void Function() show;

  /// Someone else is signed in.
  final void Function() forget;
  final void Function(StacShipError error) fail;

  /// `rows` and `files` share their places in a connection.
  String get place => kind == 'files' ? 'rows' : kind;
}

/// What the server takes in one connection.
const _room = {'rows': 10, 'runs': 50, 'jobs': 50};

/// The server sends something every 15 seconds, so after this time the connection is dead.
const _silence = Duration(seconds: 40);
const _longestRest = Duration(seconds: 15);

/// Shows what matches now, and again after every change. Everything that's watched shares a connection.
final class _Live {
  _Live(this._http) {
    var person = _http.user?.id;
    _http.onChange(() {
      if (_http.user?.id == person) return;
      final wasSomeone = person != null;
      person = _http.user?.id;
      for (final connection in [..._connections]) {
        connection.changePerson(wasSomeone);
      }
    });
  }

  final _Http _http;
  final _connections = <_Connection>{};

  void close() {
    for (final connection in [..._connections]) {
      connection.close();
    }
  }

  Stream<T> _one<T>(String kind, String what, T Function(Map<String, dynamic> json) read) => Stream.multi((out) {
        Map<String, dynamic>? now;
        _add(
          out,
          _Watch(
            kind,
            what,
            hear: (event) => now = event.data,
            show: () {
              if (now case final now?) out.add(read(now));
            },
            forget: () {},
            fail: (error) => _end(out, error),
          ),
        );
      });

  Stream<List<T>> _list<T>(
    String kind,
    String what,
    int most,
    List<_Sort> sorts,
    T Function(Map<String, dynamic> json) read,
  ) =>
      Stream.multi((out) {
        final list = _LiveList(most, sorts);
        late final _Watch watch;
        void show() {
          try {
            out.add([for (final row in list.shown) read(row)]);
          } on Object catch (error, trace) {
            // A row that its class can't read...
            out.addError(error, trace);
          }
        }

        watch = _Watch(
          kind,
          what,
          hear: list.hear,
          show: () {
            final canShow = list.sort();
            if (list.isOld) _connections.where((connection) => connection.has(watch)).firstOrNull?.restart();
            if (canShow) show();
          },
          forget: () {
            list.forget();
            show();
          },
          fail: (error) => _end(out, error),
        );
        _add(out, watch);
      });

  void _end(MultiStreamController<Object?> out, StacShipError error) {
    out.addError(error);
    out.close();
  }

  void _add(MultiStreamController<Object?> out, _Watch watch) {
    var connection = _connections.where((connection) => connection.hasRoom(watch)).firstOrNull;
    if (connection == null) {
      late final _Connection added;
      connection = added = _Connection(_http, () => _connections.remove(added));
      _connections.add(added);
    }
    connection.add(watch);
    out.onCancel = () => connection!.remove(watch);
  }

  /// Wait until what's watched is [right].
  Future<void> _until<T>(Stream<T> stream, bool Function(T value) right, _Stop stop) async {
    stop.check();
    final done = Completer<void>();
    final subscription = stream.listen(
      (value) {
        if (right(value) && !done.isCompleted) done.complete();
      },
      onError: (Object error) {
        if (!done.isCompleted) done.completeError(error);
      },
    );
    try {
      await stop.guard(done.future);
    } finally {
      await subscription.cancel();
    }
  }
}

/// A list that follows the events.
final class _LiveList {
  _LiveList(this._most, this._sorts);

  final int _most;
  final List<_Sort> _sorts;

  List<String> _key = [];
  Map<String, Map<String, dynamic>> _rows = {};

  /// The last row of the first list, if there were more. Nobody knows what is after it.
  Map<String, dynamic>? _last;
  int _countAtFirst = 0;

  /// Whether we sort like the server. Not with enums, for example, whose order only Postgres knows.
  bool _canSort = true;

  /// Whether only the server knows how the list goes on.
  bool isOld = false;
  List<Map<String, dynamic>> shown = [];

  String _keyOf(Map<String, dynamic> row) => jsonEncode([for (final column in _key) row[column]]);

  /// Like the server, which sorts by the key at last.
  int _order(Map<String, dynamic> a, Map<String, dynamic> b) {
    final order = _compare(a, b, _sorts);

    return order != 0
        ? order
        : _compare(a, b, [for (final column in _key) (column: column, down: false, nullsFirst: false)]);
  }

  void hear(_Event event) {
    switch (event) {
      case (name: 'rows', :final data):
        _key = (data['key'] as List).cast();
        final all = (data['rows'] as List).cast<Map<String, dynamic>>();
        _rows = {for (final row in all) _keyOf(row): row};
        _countAtFirst = all.length;
        _last = data['has_more'] as bool ? all.lastOrNull : null;
        _canSort = [for (var i = 1; i < all.length; i++) _order(all[i - 1], all[i]) < 0].every((isRight) => isRight);
        isOld = false;
      case (name: 'row', :final data):
        final row = data['row'] as Map<String, dynamic>;
        final known = _rows[_keyOf(row)];
        if (!_canSort && (known == null || _compare(known, row, _sorts) != 0)) isOld = true;
        _rows[_keyOf(row)] = row;
      case (name: 'gone', :final data):
        _rows.remove(_keyOf(data['key'] as Map<String, dynamic>));
        if (!_canSort && _last != null) isOld = true;
    }
  }

  /// Makes [shown]. Returns false when only the server can.
  bool sort() {
    var sorted = [..._rows.values];
    if (_canSort) {
      sorted.sort(_order);
      if (_last case final last?) {
        sorted = [...sorted.where((row) => _order(row, last) <= 0)];
        // Rows left, and those that take their place never came...
        isOld = sorted.length < _countAtFirst;
      }
    }
    if (!_canSort && isOld) return false;
    shown = [...sorted.take(_most)];

    return true;
  }

  void forget() {
    _rows = {};
    _last = null;
    shown = [];
  }
}

final class _Connection {
  _Connection(this._http, this._empty);

  final _Http _http;
  final void Function() _empty;
  final _watches = <String, _Watch>{};
  int _number = 0;
  _Stop? _now;
  bool _isPlanned = false;

  bool has(_Watch watch) => _watches.containsValue(watch);
  bool hasRoom(_Watch watch) =>
      _watches.values.where((other) => other.place == watch.place).length < _room[watch.place]!;

  void add(_Watch watch) {
    _watches['q${_number++}'] = watch;
    restart();
  }

  /// The connection stays open for the others, and forgets this one when it connects again.
  void remove(_Watch watch) {
    _watches.removeWhere((_, known) => identical(known, watch));
    if (_watches.isEmpty) close();
  }

  void close() {
    _watches.clear();
    _now?.now();
    _now = null;
    _empty();
  }

  void changePerson(bool wasSomeone) {
    if (wasSomeone) {
      for (final watch in [..._watches.values]) {
        watch.forget();
      }
    }
    restart();
  }

  /// Connect with everything that's watched now. Once, even if several are added at the same time.
  void restart() {
    if (_isPlanned) return;
    _isPlanned = true;
    scheduleMicrotask(() {
      _isPlanned = false;
      _now?.now();
      if (_watches.isEmpty) return;
      unawaited(_stay(_now = _Stop()));
    });
  }

  Future<void> _stay(_Stop stop) async {
    await _http.ready;
    for (var failures = 0; !stop.isDone;) {
      final (person, started) = (_http.user?.id, DateTime.now());
      var wait = Duration.zero;
      try {
        await _listen({..._watches}, stop);
      } on StacShipError catch (error) {
        // Whoever stopped it or signed out has started a new one, if there's still something to watch...
        if (stop.isDone || _http.user?.id != person) return;
        if (_isRefusal(error)) {
          await _dropWrong(error, stop);
          if (_watches.isEmpty) return _empty();
        }
        wait = error.retryAfter ?? Duration.zero;
      } on Exception {
        // It broke off...
      }
      if (stop.isDone) return;
      // It usually ends after some minutes. One that ends at once is a failure, too...
      failures = DateTime.now().difference(started) > const Duration(seconds: 5) ? 0 : failures + 1;
      final rest = Duration(milliseconds: min(500 * pow(2, min(failures, 10)).toInt(), _longestRest.inMilliseconds));
      final own = rest * (0.5 + _random.nextDouble());
      await stop.pause(wait > own ? wait : own).catchError((_) {});
    }
  }

  static bool _isRefusal(StacShipError error) => error.status >= 400 && error.status < 500 && error.status != 429;

  /// The server refuses all of it when one is wrong. Find out which, tell them, and go on with the others.
  Future<void> _dropWrong(StacShipError error, _Stop stop) async {
    void drop(String name, _Watch watch, StacShipError reason) {
      if (_watches.remove(name) != null) watch.fail(reason);
    }

    final all = [..._watches.entries];
    if (all.length == 1) return drop(all.single.key, all.single.value, error);
    for (final MapEntry(key: name, value: watch) in all) {
      final alone = _Stop(stop.done);
      try {
        final answer = await _open({name: watch}, alone);
        unawaited(answer.stream.listen(null, onError: (_) {}).cancel());
      } on StacShipError catch (reason) {
        if (stop.isDone) return;
        if (_isRefusal(reason)) drop(name, watch, reason);
      } finally {
        alone.now();
      }
    }
  }

  Future<http.StreamedResponse> _open(Map<String, _Watch> watches, _Stop stop) {
    final body = <String, Object>{};
    for (final MapEntry(key: name, value: watch) in watches.entries) {
      if (watch.place == 'rows') {
        (body.putIfAbsent(watch.kind, () => <String, String>{}) as Map<String, String>)[name] = watch.what;
      } else {
        (body.putIfAbsent(watch.kind, () => <String>{}) as Set<String>).add(watch.what);
      }
    }

    return _http.open(
      '/live',
      body: {
        for (final MapEntry(:key, :value) in body.entries) key: value is Set ? [...value] : value
      },
      stop: stop,
    );
  }

  /// Until the server ends the connection.
  Future<void> _listen(Map<String, _Watch> watches, _Stop stop) async {
    final own = _Stop(stop.done);
    StreamSubscription<String>? subscription;
    Timer? timer;
    try {
      final answer = await _open(watches, own);
      final done = Completer<void>();
      var (heard, text) = (DateTime.now(), '');
      subscription = answer.stream.transform(utf8.decoder).listen(
        (piece) {
          heard = DateTime.now();
          final parts = (text + piece).split('\n\n');
          text = parts.removeLast();
          if (!stop.isDone) _tell(watches, parts.map(_parse).nonNulls.toList());
        },
        onError: (Object _) {
          if (!done.isCompleted) done.complete();
        },
        onDone: () {
          if (!done.isCompleted) done.complete();
        },
        cancelOnError: true,
      );
      // By the clock on the wall, because a phone also stops the timers of an app that sleeps...
      timer = Timer.periodic(const Duration(seconds: 5), (_) {
        if (DateTime.now().difference(heard) > _silence && !done.isCompleted) done.complete();
      });
      await own.guard(done.future);
    } finally {
      timer?.cancel();
      own.now();
      unawaited(subscription?.cancel().catchError((_) {}));
    }
  }

  void _tell(Map<String, _Watch> watches, List<_Event> events) {
    final heard = <_Watch>{};
    for (final event in events) {
      for (final MapEntry(key: name, value: watch) in watches.entries) {
        final isFor = event.name == 'run' || event.name == 'job'
            ? watch.kind == '${event.name}s' && watch.what == event.data['id']
            : name == event.data['query'];
        if (!isFor || !identical(_watches[name], watch)) continue;
        watch.hear(event);
        heard.add(watch);
      }
    }
    for (final watch in heard) {
      if (has(watch)) watch.show();
    }
  }
}

final _eventLines = RegExp(r'^event: (\w+)\ndata: (.*)$', multiLine: true);

/// One event. Lines without one only keep the connection open.
_Event? _parse(String text) {
  final found = _eventLines.firstMatch(text);

  return found == null ? null : (name: found[1]!, data: jsonDecode(found[2]!) as Map<String, dynamic>);
}
