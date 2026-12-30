/// The SDK of StacShip: rows, sign-in, files, agents, jobs and live updates of a project.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show Hmac, sha256;
import 'package:http/http.dart' as http;

import 'api.dart';
import 'table.dart';

export 'api.dart';
export 'table.dart';

part 'src/auth.dart';
part 'src/files.dart';
part 'src/http.dart';
part 'src/jobs.dart';
part 'src/live.dart';
part 'src/rows.dart';
part 'src/runs.dart';

/// A project, seen from an app or a server.
///
/// In an app, make one for the whole app. On a server that acts for users, make one for each request, with [token].
final class StacShip {
  /// [url] is the address of the StacShip server, such as `https://api.example.com`, and [key] the project's public
  /// key, or a secret key on a server. [token] is the access token of the user to act as, for a server that got it with
  /// a request. Without [store], people have to sign in again when the app starts.
  StacShip({required String url, required String key, String? token, SessionStore? store, http.Client? client})
      : _http = _Http(url, key, token, store, client ?? http.Client());

  final _Http _http;
  late final _live = _Live(_http);
  late final _addresses = _Addresses(_http);

  late final auth = Auth._(_http);

  /// The people who have an account in the app. Only for secret keys.
  late final users = People._(_http);
  late final agents = Agents._(_http, _live);

  /// Only for secret keys.
  late final jobs = JobQueue._(_http, _live);

  /// When the saved session is read. Wait for it before the first screen, so that it knows who is signed in. Requests
  /// wait for it by themselves.
  Future<void> get ready => _http.ready;

  /// The rows of a table or view.
  Query<Row, Row> from<Row>(DbTable<Row> table) => Query._(_http, _live, table, table.read);

  /// The files of a bucket.
  Bucket files(String bucket) => Bucket._(_http, _live, _addresses, bucket);

  /// Ends all connections. A server or a command that has done its work can't end before that.
  void close() {
    _live.close();
    _http.client.close();
  }
}
