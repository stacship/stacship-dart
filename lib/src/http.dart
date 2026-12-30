part of '../stacship.dart';

/// Every call that doesn't work throws this. Decide on [code]; the texts can change.
final class StacShipError implements Exception {
  const StacShipError(this.code, this.message, this.fix, {this.status = 0, this.retryAfter});

  /// New codes can be added, so handle ones you don't know by [status].
  final ErrorCode code;
  final String message;

  /// What to do about it, for people and coding agents.
  final String fix;

  /// Of the answer, or 0 if there was none.
  final int status;

  /// For `rate_limited`: how long to wait.
  final Duration? retryAfter;

  @override
  String toString() => 'StacShipError ${code.value}: $message $fix';
}

/// Where the session is kept, so that people stay signed in. Use something that only the app can read, such as the
/// package `flutter_secure_storage`.
abstract interface class SessionStore {
  Future<String?> read(String name);

  /// Keeps [value], or deletes it if it's null.
  Future<void> write(String name, String? value);
}

const _tries = 4;

/// A renewal starts this long before the token ends.
const _early = Duration(seconds: 30);

/// How long an answer may take. The server's own limits are shorter.
const _longest = Duration(seconds: 60);

/// Whoever has to wait longer than this gets the error instead.
const _longestPause = Duration(seconds: 10);

/// With these, the server did nothing.
const _untouched = [ErrorCode.projectBusy, ErrorCode.tableLocked];

/// Flutter and browsers. There, everyone can read the code and its keys.
const _inApp = bool.fromEnvironment('dart.library.ui') || _inBrowser;
const _inBrowser = bool.fromEnvironment('dart.library.js_interop');

final _random = Random.secure();

String _bytesToText(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');
String _randomText(int length) => _bytesToText([for (var i = 0; i < length; i++) _random.nextInt(256)]);

/// An address's query without what wasn't given.
String _query(Map<String, Object?> values) {
  final given = {
    for (final MapEntry(:key, :value) in values.entries)
      if (value != null) key: '$value',
  };

  return given.isEmpty ? '' : '?${Uri(queryParameters: given).query}';
}

/// Says that something should end. It can only do so once.
final class _Stop {
  _Stop([Future<void>? from]) {
    from?.then((_) => now(), onError: (_) => now());
  }

  final _done = Completer<void>();

  bool get isDone => _done.isCompleted;
  Future<void> get done => _done.future;

  void now() {
    if (!isDone) _done.complete();
  }

  void check() {
    if (isDone) throw const StacShipError(ErrorCode.cancelled, 'This was cancelled.', 'Start it again if you need it.');
  }

  /// What [work] gives, or `cancelled` as soon as this ends.
  Future<T> guard<T>(Future<T> work) => Future.any([
        work,
        done.then((_) {
          check();
          throw StateError('It has ended');
        }),
      ]);

  Future<void> pause(Duration time) async {
    final ended = Completer<void>();
    final timer = Timer(time, ended.complete);
    try {
      await guard(ended.future);
    } finally {
      timer.cancel();
    }
  }
}

final class _Session {
  _Session(this.json);

  /// What was just answered, with the time when it ends.
  factory _Session.begin(Map<String, dynamic> json) =>
      _Session({...json, 'ends': DateTime.now().millisecondsSinceEpoch + (json['expires_in'] as int) * 1000});

  static _Session? read(String? text) {
    try {
      final session = _Session(jsonDecode(text ?? 'null') as Map<String, dynamic>);

      return session.refreshToken.isNotEmpty && session.user.id.isNotEmpty && session.ends > 0 ? session : null;
    } on Object {
      return null;
    }
  }

  final Map<String, dynamic> json;

  String get accessToken => json['access_token'] as String;
  String get refreshToken => json['refresh_token'] as String;
  int get ends => json['ends'] as int;
  User get user => User(json['user'] as Map<String, dynamic>);

  int get _left => ends - DateTime.now().millisecondsSinceEpoch;
  bool get hasEnded => _left <= 0;
  bool isGood(String? refused) => accessToken != refused && _left > _early.inMilliseconds;
}

/// Sends requests, and keeps the session that they need.
final class _Http {
  _Http(String url, this._key, this._token, this._store, this.client)
      : url = '${url.replaceFirst(RegExp(r'/+$'), '')}/api/v1' {
    if (_inApp && _key.startsWith('stacship_secret_')) {
      throw const StacShipError(
        ErrorCode.secretKeyInApp,
        'This is a secret key. Everyone who has the app could read it and reach all data.',
        'Use the project\'s public key here, and revoke this one if someone else ever got the app.',
      );
    }
    ready = _load();
  }

  final String url;
  final http.Client client;
  final String _key;
  final String? _token;
  final SessionStore? _store;
  late final Future<void> ready;

  _Session? _session;
  String _known = 'null';
  Future<String?>? _renewing;
  Future<void> _writing = Future.value();

  /// Whether what the store says counts. Not if it lost something.
  bool _storeWorks = true;
  final _listeners = <void Function()>{};

  String get _name => 'stacship.${Uri.parse(url).authority}.${_key.substring(max(0, _key.length - 12))}';
  String get host => Uri.parse(url).host;
  User? get user => _session?.user;

  Future<void> _load() async {
    _session = _Session.read(await readKept());
    _known = _describe();
  }

  /// Something that has to outlive the app. Without a store, or with one that doesn't work, it's null.
  Future<String?> readKept([String what = '']) async {
    try {
      return await _store?.read('$_name$what');
    } on Object {
      _storeWorks = false;
      return null;
    }
  }

  Future<void> keep(String? value, [String what = '']) => _writing = _writing.then((_) async {
        try {
          await _store?.write('$_name$what', value);
        } on Object {
          _storeWorks = false;
          // Without the reason, because nobody knows what is in it...
          _report('The session could not be saved, so the person has to sign in again when the app starts.');
        }
      });

  Future<void> save(_Session? session) {
    _session = session;
    final written = keep(session == null ? null : jsonEncode(session.json));
    _tell();

    return written;
  }

  Future<void> saveUser(User user) async {
    final saved = _session;
    if (saved?.user.id == user.id) await save(_Session({...saved!.json, 'user': user.json}));
  }

  /// Called when someone else is signed in, or something about them changes.
  void Function() onChange(void Function() listener) {
    // Two of the same function are two listeners...
    void own() => listener();
    _listeners.add(own);

    return () => _listeners.remove(own);
  }

  String _describe() => jsonEncode(user?.json);

  void _tell() {
    final now = _describe();
    if (now == _known) return;
    _known = now;
    for (final listener in [..._listeners]) {
      listener();
    }
  }

  /// The user's access token, renewed if it ends soon or the server refused it.
  Future<String?> token([String? refused]) async {
    await ready;
    if (_token != null) return _token;
    final saved = _session;
    if (saved == null || saved.isGood(refused)) return saved?.accessToken;

    return _renewing ??= _renew(refused).whenComplete(() => _renewing = null);
  }

  Future<String?> _renew(String? refused) async {
    await _readAgain();
    final saved = _session;
    if (saved == null || saved.isGood(refused)) return saved?.accessToken;
    bool isSame() => _session?.refreshToken == saved.refreshToken;
    try {
      final body = {'refresh_token': saved.refreshToken};
      final answer = await send('/auth/refresh', method: 'POST', body: body, alone: true, repeat: true);
      final next = _Session.begin(answer as Map<String, dynamic>);
      if (isSame()) await save(next);

      return next.accessToken;
    } on StacShipError catch (error) {
      final isOver = [400, 401, 403].contains(error.status) && !error.code.value.startsWith('key_');
      if (isOver && isSame()) await save(null);
      // Without a connection, the old one still works for its last seconds...
      if (!isOver && saved.accessToken != refused && !saved.hasEnded) return saved.accessToken;
      rethrow;
    }
  }

  /// Another tab of the browser, or another part of the app, may have renewed it or signed out.
  Future<void> _readAgain() async {
    if (_store == null) return;
    await _writing;
    final before = _session;
    final kept = _Session.read(await readKept());
    if (!_storeWorks || !identical(_session, before) || kept?.refreshToken == before?.refreshToken) return;
    _session = kept;
    _tell();
  }

  /// Send a request and read its answer.
  Future<Object?> send(
    String path, {
    String method = 'GET',
    Object? body,
    bool alone = false,
    bool repeat = false,
    String? idempotencyKey,
    _Stop? stop,
  }) =>
      _attempt(
        path,
        method: method,
        body: body,
        alone: alone,
        isSafe: repeat || method == 'GET' || idempotencyKey != null,
        idempotencyKey: idempotencyKey,
        stop: stop ?? _Stop(),
        read: (answer) async => jsonDecode(await answer.stream.bytesToString()),
      );

  /// Like [send], for an answer that is an object.
  Future<Map<String, dynamic>> ask(
    String path, {
    String method = 'GET',
    Object? body,
    bool alone = false,
    bool repeat = false,
    String? idempotencyKey,
    _Stop? stop,
  }) async =>
      await send(
        path,
        method: method,
        body: body,
        alone: alone,
        repeat: repeat,
        idempotencyKey: idempotencyKey,
        stop: stop,
      ) as Map<String, dynamic>;

  /// Send a request and return the answer as soon as it begins.
  Future<http.StreamedResponse> open(String path, {required Object body, required _Stop stop}) => _attempt(path,
      method: 'POST', body: body, alone: false, isSafe: false, stop: stop, read: (answer) async => answer);

  Future<T> _attempt<T>(
    String path, {
    required String method,
    required Object? body,
    required bool alone,
    required bool isSafe,
    required _Stop stop,
    required Future<T> Function(http.StreamedResponse answer) read,
    String? idempotencyKey,
  }) async {
    final bytes = body == null ? null : utf8.encode(jsonEncode(body));
    await ready;
    final person = user?.id;
    String? refused;

    for (var turn = 1;; turn++) {
      stop.check();
      final token = alone ? null : await this.token(refused);
      // Never do with one person's permissions what another one asked for...
      if (!alone && user?.id != person) {
        throw const StacShipError(
          ErrorCode.signedOut,
          'Someone signed in or out before this was sent.',
          'Try it again if it still makes sense.',
        );
      }

      // An answer that goes on still has to end with `stop`...
      final clock = _Stop(stop.done);
      final timer = Timer(_longest, clock.now);
      final StacShipError error;
      try {
        final request = http.AbortableRequest(method, Uri.parse('$url$path'), abortTrigger: clock.done);
        request.headers.addAll({
          'apikey': _key,
          if (token != null) 'Authorization': 'Bearer $token',
          if (bytes != null) 'Content-Type': 'application/json',
          if (idempotencyKey != null) 'Idempotency-Key': idempotencyKey,
        });
        if (bytes != null) request.bodyBytes = bytes;
        final answer = await clock.guard(client.send(request));
        if (answer.statusCode >= 200 && answer.statusCode < 300) return await clock.guard(read(answer));
        error = await clock.guard(_errorOf(answer));
      } on Exception {
        stop.check();
        if (isSafe && turn < _tries) {
          await stop.pause(Duration(milliseconds: (250 * pow(2, turn) * (0.5 + _random.nextDouble())).round()));
          continue;
        }
        throw StacShipError(
          ErrorCode.noConnection,
          '$host didn\'t answer.',
          isSafe
              ? 'Check the connection and try again.'
              : 'Check the connection. It may have been done, so look before you try again.',
        );
      } finally {
        timer.cancel();
      }

      if (error.code == ErrorCode.tokenInvalid && token != null && refused == null && _token == null) {
        refused = token;
        continue;
      }
      final wasUntouched = error.status == 429 || _untouched.contains(error.code);
      final isPassing = wasUntouched || (isSafe && [502, 503, 504].contains(error.status));
      final wait = error.retryAfter ?? Duration(seconds: turn);
      if (!isPassing || turn >= _tries || wait > _longestPause) throw error;
      await stop.pause(wait * (1 + _random.nextDouble() / 4));
    }
  }
}

/// The error that an answer has. A proxy in front of the server answers with something else.
Future<StacShipError> _errorOf(http.StreamedResponse answer) async {
  final seconds = int.tryParse(answer.headers['retry-after'] ?? '');
  Object? found;
  try {
    found = jsonDecode(await answer.stream.bytesToString());
  } on FormatException {
    // Not from StacShip...
  }
  final (code, message, fix) = switch (found) {
    {'error': {'code': final String code, 'message': final String message, 'fix': final String fix}} => (
        ErrorCode(code),
        message,
        fix,
      ),
    _ => (ErrorCode.serverError, 'The server answered with ${answer.statusCode}.', 'Try again later.'),
  };

  return StacShipError(
    code,
    message,
    fix,
    status: answer.statusCode,
    retryAfter: seconds == null ? null : Duration(seconds: seconds),
  );
}

/// For what no call can throw.
// ignore: avoid_print
void _report(String message) => print('StacShip: $message');
