part of '../stacship.dart';

const _uploadTries = 3;

/// Addresses are asked for again this long before they end.
const _addressEarly = Duration(seconds: 60);
const _mostAddresses = 1000;

/// The addresses that this app has asked for. They're only for the person who asked.
final class _Addresses {
  _Addresses(_Http http) {
    var person = http.user?.id;
    http.onChange(() {
      if (http.user?.id != person) _known.clear();
      person = http.user?.id;
    });
  }

  final _known = <String, Future<StoredFile>>{};

  Future<StoredFile> get(String path, Future<StoredFile> Function() ask) async {
    final known = _known[path];
    if (known != null) {
      final ends = (await known).urlExpiresAt;
      if (ends == null || ends.difference(DateTime.now()) > _addressEarly) return known;
    }
    final asked = ask();
    if (_known.length >= _mostAddresses) _known.clear();
    _known[path] = asked;
    try {
      return await asked;
    } on Object {
      _known.removeWhere((_, file) => identical(file, asked));
      rethrow;
    }
  }

  void forget(String path) => _known.remove(path)?.ignore();
}

/// The files of one bucket.
final class Bucket {
  Bucket._(this._http, this._live, this._addresses, this.name);

  final _Http _http;
  final _Live _live;
  final _Addresses _addresses;
  final String name;

  String _at([String path = '']) =>
      '/storage/${[name, if (path.isNotEmpty) ...path.split('/')].map(Uri.encodeComponent).join('/')}';

  /// Upload a file. It exists once this returns, all of it or nothing. For large files, [uploadFrom] needs less memory.
  ///
  /// [type] is such as `image/png`. A file that is there is only replaced with [replace]; otherwise that's
  /// `already_exists`. [onProgress] gets a number from 0 to 1, in browsers only at the start and the end.
  Future<StoredFile> upload(
    String path,
    List<int> bytes, {
    String type = 'application/octet-stream',
    bool replace = false,
    void Function(double share)? onProgress,
    Future<void>? cancel,
  }) =>
      uploadFrom(
        path,
        () => Stream.fromIterable([for (var at = 0; at < bytes.length; at += _piece) _part(bytes, at)]),
        size: bytes.length,
        type: type,
        replace: replace,
        onProgress: onProgress,
        cancel: cancel,
      );

  static const _piece = 64 * 1024;
  static List<int> _part(List<int> bytes, int at) {
    final end = min(at + _piece, bytes.length);

    return bytes is Uint8List ? Uint8List.sublistView(bytes, at, end) : bytes.sublist(at, end);
  }

  /// Like [upload], for a file that is read while it's sent, as in `uploadFrom(path, file.openRead, size: await
  /// file.length())`. [read] is called again if the connection breaks off.
  Future<StoredFile> uploadFrom(
    String path,
    Stream<List<int>> Function() read, {
    required int size,
    String type = 'application/octet-stream',
    bool replace = false,
    void Function(double share)? onProgress,
    Future<void>? cancel,
  }) async {
    final stop = _Stop(cancel);
    final body = {'path': path, 'size': size, 'type': type, 'replace': replace};
    final upload = await _http.ask(_at(), method: 'POST', body: body, repeat: true, stop: stop);

    onProgress?.call(0);
    for (var turn = 1;; turn++) {
      int status;
      try {
        status = await stop.guard(_put(upload, read(), size, stop, onProgress));
      } on Exception {
        status = 0;
      }
      stop.check();
      if (status >= 200 && status < 300) break;
      if (turn >= _uploadTries || (status >= 400 && status < 500)) {
        // Without the address, which lets anyone upload...
        throw StacShipError(
          status == 0 ? ErrorCode.noConnection : ErrorCode.uploadIncomplete,
          status == 0 ? 'The file didn\'t get to the storage.' : 'The storage refused the file with $status.',
          'Check the connection and upload the file again.',
          status: status,
        );
      }
      await stop.pause(Duration(milliseconds: 500 * (1 << turn)));
    }
    final id = upload['id'] as String;
    final stored = await _http.ask('/uploads/$id', method: 'POST', repeat: true, stop: stop);
    _addresses.forget(_at(path));
    onProgress?.call(1);

    return StoredFile(stored);
  }

  /// Returns the status of the storage's answer.
  Future<int> _put(
    Map<String, dynamic> upload,
    Stream<List<int>> content,
    int size,
    _Stop stop,
    void Function(double share)? onProgress,
  ) async {
    final address = Uri.parse(upload['url'] as String);
    final request = http.AbortableStreamedRequest(upload['method'] as String, address, abortTrigger: stop.done)
      ..contentLength = size;
    for (final MapEntry(:key, :value) in (upload['headers'] as Map<String, dynamic>).entries) {
      if (!['host', 'content-length'].contains(key.toLowerCase())) request.headers[key] = value as String;
    }
    final answer = _http.client.send(request);
    var sent = 0;
    final counted = content.map((bytes) {
      stop.check();
      sent += bytes.length;
      // A browser reads everything before it sends anything...
      if (size > 0 && !_inBrowser) onProgress?.call(min(sent / size, 0.99));
      return bytes;
    });
    // If this fails, so does the request...
    unawaited(request.sink.addStream(counted).then((_) => request.sink.close(), onError: (_) => request.sink.close()));
    final http.StreamedResponse(:statusCode, :stream) = await answer;
    await stream.drain<void>().catchError((_) {});

    return statusCode;
  }

  /// What is known about a file, with an address that works for 10 minutes.
  Future<StoredFile> get(String path) async => StoredFile(await _http.ask(_at(path)));

  /// An address of the file, for example for `Image.network`. It's kept and used again until it ends.
  Future<String> url(String path) async {
    final file = await _addresses.get(_at(path), () => get(path));

    return file.url ??
        (throw const StacShipError(
          ErrorCode.notFound,
          'The content of this file is gone.',
          'Upload it again, with `replace`.',
          status: 404,
        ));
  }

  /// The content of a file.
  Future<Uint8List> download(String path, {Future<void>? cancel}) async {
    final stop = _Stop(cancel);
    final address = Uri.parse(await url(path));
    try {
      final request = http.AbortableRequest('GET', address, abortTrigger: stop.done);
      final answer = await stop.guard(_http.client.send(request));
      if (answer.statusCode == 200) return await stop.guard(answer.stream.toBytes());
    } on Exception {
      stop.check();
    }
    _addresses.forget(_at(path));

    throw const StacShipError(
      ErrorCode.noConnection,
      'The file didn\'t arrive.',
      'Check the connection and try again.',
    );
  }

  /// In the order of their paths, 100 without [limit]. Send `next` as [after] for the following ones.
  Future<Files> list({String? prefix, String? after, int? limit}) async =>
      Files(await _http.ask('${_at()}${_query({'prefix': prefix, 'after': after, 'limit': limit})}'));

  /// The files now, and again after every change, sorted by path. `storage.files` has to be in `[live]`. They have no
  /// address, so ask for it with [url].
  Stream<List<StoredFile>> live({String? prefix, int? limit}) => _live._list(
        'files',
        '$name${_query({'prefix': prefix, 'limit': limit})}',
        limit ?? 100,
        const [(column: 'path', down: false, nullsFirst: false)],
        (json) => StoredFile({...json, 'bucket': name}),
      );

  Future<DeletedFile> delete(String path) async {
    final deleted = await _http.ask(_at(path), method: 'DELETE');
    _addresses.forget(_at(path));

    return DeletedFile(deleted);
  }
}
