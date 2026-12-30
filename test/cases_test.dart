// What `cases.json` says without a server, and what only this SDK does.
import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stacship/stacship.dart';
import 'package:test/test.dart';

import 'support.dart';

typedef Answer = FutureOr<http.StreamedResponse> Function(http.Request request, int number);

http.StreamedResponse text(String body, [int status = 200, Map<String, String> headers = const {}]) =>
    http.StreamedResponse(Stream.value(utf8.encode(body)), status, headers: headers);
http.StreamedResponse json(Object? body, [int status = 200, Map<String, String> headers = const {}]) =>
    text(jsonEncode(body), status, headers);
http.StreamedResponse error(String code, int status, [Map<String, String> headers = const {}]) => json(
      {
        'error': {'code': code, 'message': 'No.', 'fix': 'Do.'},
      },
      status,
      headers,
    );

/// A client whose requests go to [answer], and what it sent.
(StacShip, List<http.Request>) standIn(Answer answer, {SessionStore? store}) {
  final sent = <http.Request>[];
  final client = MockClient.streaming((request, body) async {
    final whole = http.Request(request.method, request.url)
      ..headers.addAll(request.headers)
      ..bodyBytes = await body.toBytes();
    sent.add(whole);

    return answer(whole, sent.length);
  });
  final app = StacShip(url: 'http://stacship.test/', key: 'stacship_public_of_nobody', store: store, client: client);
  addTearDown(app.close);

  return (app, sent);
}

AnyRow session(String id, {int number = 1, int expiresIn = 900}) => {
      'access_token': 'access-$id-$number',
      'refresh_token': 'refresh-$id-$number',
      'expires_in': expiresIn,
      'user': {'id': id, 'email': '$id@example.test', 'role': 'user', 'blocked': false},
    };

/// An address without the freedom that its encoding has: `*` and `%2A` are the same.
List<String> plain(String address) => address.split(RegExp('[?&=]')).map(Uri.decodeQueryComponent).toList();

void main() {
  for (final {'steps': steps as List, 'address': address as String} in (cases['queries'] as List).cast<AnyRow>()) {
    test('the address $address', () async {
      final (app, sent) = standIn((_, __) => json({'data': <Object>[], 'has_more': false}));
      await build(app, 'orders', steps).get();
      expect(plain(sent.single.url.toString().split('/data/').last), plain(address));
    });
  }

  for (final list in (cases['lists'] as List).cast<AnyRow>()) {
    test('a live list: ${list['about']}', () async {
      Stream<List<int>> stream(List<dynamic> events) async* {
        final all = [
          for (final [name, data as AnyRow] in events.cast<List<dynamic>>())
            'event: $name\ndata: ${jsonEncode({'query': 'q0', ...data})}\n\n',
        ];
        // In pieces that end anywhere...
        final bytes = utf8.encode(': hello\n\n${all.join()}');
        for (var at = 0; at < bytes.length; at += 37) {
          yield bytes.skip(at).take(37).toList();
          await Future<void>.delayed(Duration.zero);
        }
        await pause(300);
      }

      final (app, sent) = standIn(
        (_, number) => http.StreamedResponse(
          stream((number > 1 ? list['again'] ?? list['events'] : list['events']) as List),
          200,
        ),
      );
      var shown = <Object?>[];
      final listening = build(app, 'orders', list['steps'] as List).live().listen((rows) {
        shown = [for (final row in rows) row['id']];
      });
      await until(() => jsonEncode(shown) == jsonEncode(list['shown']), '${list['about']}, not $shown', 2);
      await pause(80);
      await listening.cancel();
      expect(shown, list['shown']);
      expect(sent.length, list['connects']);
    });
  }

  for (final answer in (cases['answers'] as List).cast<AnyRow>()) {
    test(answer['about'], () async {
      final (app, sent) = standIn((_, number) {
        final headers = {if (answer['retryAfter'] case final int seconds) 'retry-after': '$seconds'};
        return switch ((answer['answers'] as List)[number - 1]) {
          0 => throw http.ClientException('no connection'),
          200 => json({'data': <Object>[], 'has_more': false, 'affected': 1, 'id': 'a'}),
          429 => error('rate_limited', 429, headers),
          final int status => text('<h1>Bad gateway</h1>', status),
          final code => error(code as String, code == 'project_busy' ? 503 : 400, headers),
        };
      });
      final orders = app.from(DbTable.named('orders'));
      final work = switch (answer['method']) {
        'read' => orders.limit(1).get(),
        'insert' => orders.insert(const NewRow({'id': 1})),
        _ => app.agents.start('helper'),
      };
      if (answer['ends'] == 'ok') {
        await work;
      } else {
        expect((await failure(work)).code, answer['ends']);
      }
      expect(sent.length, answer['sent']);
      if (answer['method'] == 'start') {
        expect({for (final request in sent) request.headers['Idempotency-Key']}, hasLength(1));
      }
    });
  }

  test('an answer that is cut off is read again, and cancelling ends the waiting', () async {
    final (app, _) = standIn(
      (_, number) => number == 1
          ? text('{"data": [{"id"')
          : json({
              'data': [
                {'id': 5},
              ],
              'has_more': false,
            }),
    );
    expect((await app.from(DbTable.named('orders')).first())!['id'], 5);

    final (slow, _) = standIn((_, __) => Completer<http.StreamedResponse>().future);
    final cancelled = failure(slow.from(DbTable.named('orders')).get(cancel: pause(30)));
    expect((await cancelled.timeout(const Duration(seconds: 1))).code, ErrorCode.cancelled);
  });

  test('a call that StacShip signs is accepted, and no other', () {
    // From the documentation of Standard Webhooks.
    const secret = 'whsec_MfKQ9r8GKYqrTwjUPD8ILPZIo2LaLaSw';
    JobToDo read(int time, String body, {int? sign, bool isSigned = true}) {
      final key = base64.decode(secret.substring(6));
      final signature = Hmac(sha256, key).convert(utf8.encode('msg_1.${sign ?? time}.$body')).bytes;
      final headers = {
        'Webhook-Id': 'msg_1',
        'Webhook-Timestamp': '$time',
        'Webhook-Signature': 'v1,AAAA v1,${base64.encode(signature)}',
      };

      return readJob(headers: isSigned ? headers : {}, body: body, secret: secret);
    }

    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    expect(read(now, '{"id":"5"}').id, '5');
    final refused = throwsA(isA<StacShipError>().having((error) => error.code, 'code', ErrorCode.signatureInvalid));
    expect(() => read(now, '{}', sign: 1), refused);
    expect(() => read(now - 400, '{}'), refused);
    expect(() => read(now, '{}', isSigned: false), refused);
  });

  test('two parts of an app with one store share the session, also when it ends', () async {
    final store = Kept();
    var renewals = 0;
    Future<http.StreamedResponse> answer(http.Request request, int _) async {
      final path = request.url.path.split('/v1').last;
      if (path == '/auth/sign-in') return json(session('ann', expiresIn: 1));
      if (path == '/auth/sign-out') return json({'sessions_ended': 1});
      if (path != '/auth/refresh') {
        return json({
          'data': [
            {'token': request.headers['Authorization']},
          ],
          'has_more': false,
        });
      }
      renewals++;
      final isRight = jsonDecode(request.body)['refresh_token'] == 'refresh-ann-1';

      return isRight ? json(session('ann', number: 2)) : error('token_invalid', 401);
    }

    final (first, _) = standIn(answer, store: store);
    expect(first.auth.user, isNull);
    await first.auth.signIn(email: 'ann@example.test', password: 'x');
    final (second, _) = standIn(answer, store: store);
    final seen = <String?>[];
    second.auth.changes.listen((user) => seen.add(user?.id));
    await second.ready;
    expect(second.auth.user!.id, 'ann');
    final orders = DbTable.named('orders');
    expect((await first.from(orders).first())!['token'], 'Bearer access-ann-2');
    expect((await second.from(orders).first())!['token'], 'Bearer access-ann-2');
    expect(renewals, 1);

    store.change({'ends': 1});
    final (third, _) = standIn(answer, store: store);
    await third.ready;
    await first.auth.signOut();
    // It finds out when it wants to renew, and is nobody then...
    expect(await failure(third.from(orders).get()).then((error) => error.code), ErrorCode.signedOut);
    expect(third.auth.user, isNull);
    expect(seen, [null, 'ann'].skip(1));
    expect(store.values, isEmpty);
  });

  test('a store that does not work signs nobody out', () async {
    final store = Kept()..works = false;
    final said = <String>[];
    await runZoned(() async {
      final (app, _) = standIn(
        (request, _) => json(
          request.url.path.endsWith('/sign-in')
              ? session('ann', expiresIn: 1)
              : request.url.path.endsWith('/refresh')
                  ? session('ann', number: 2)
                  : {'data': <Object>[], 'has_more': false},
        ),
        store: store,
      );
      await app.auth.signIn(email: 'ann@example.test', password: 'x');
      await app.from(DbTable.named('orders')).get();
      expect(app.auth.user!.id, 'ann');
    }, zoneSpecification: ZoneSpecification(print: (_, __, ___, line) => said.add(line)));
    expect(said, hasLength(2));
    expect(said.join(), isNot(contains('refresh')));
  });

  test('a broken saved session is none', () async {
    for (final broken in ['{', '5', '{}', '{"refresh_token":"x"}']) {
      final store = Kept()..values['stacship.stacship.test.ic_of_nobody'] = broken;
      final (app, _) = standIn((_, __) => json({}), store: store);
      await app.ready;
      expect(app.auth.user, isNull);
    }
  });

  test('a sign-in with Google goes on after the app was closed, and only with an address of its own', () async {
    final store = Kept();
    Answer answer(List<AnyRow> sent) => (request, _) {
          sent.add(jsonDecode(request.body) as AnyRow);
          return json(
              request.url.path.endsWith('/web') ? {'url': 'https://google.test/', 'expires_in': 600} : session('ann'));
        };
    final sent = <AnyRow>[];
    final (app, _) = standIn(answer(sent), store: store);
    final came = Uri.parse('com.example.shop:/welcome?code=once');
    expect(await app.auth.finishSignIn(came), isNull);
    final address = await app.auth.signInWith(SignInProvider.google, redirectUrl: 'com.example.shop:/welcome');
    expect(address, Uri.parse('https://google.test/'));

    final (again, _) = standIn(answer(sent), store: store);
    expect((await again.auth.finishSignIn(came))!.id, 'ann');
    final hash = sha256.convert(utf8.encode(sent.last['code_verifier'] as String)).bytes;
    expect(sent.first['code_challenge'], base64Url.encode(hash).replaceAll('=', ''));
    expect(store.values, hasLength(1));
    expect(await again.auth.finishSignIn(came), isNull);

    await again.auth.signInWith(SignInProvider.google, redirectUrl: 'com.example.shop:/welcome');
    final refused = Uri.parse('com.example.shop:/welcome?error=access_denied&error_description=Changed+their+mind');
    expect((await failure(again.auth.finishSignIn(refused))).code, 'access_denied');
  });

  test('a row that its class cannot read is an error, and the list goes on', () async {
    final events = StreamController<List<int>>();
    addTearDown(events.close);
    final (app, _) = standIn((_, __) => http.StreamedResponse(events.stream, 200));
    void send(String name, AnyRow data) =>
        events.add(utf8.encode('event: $name\ndata: ${jsonEncode({'query': 'q0', ...data})}\n\n'));
    final table = DbTable<int>('orders', (json) => json['id'] as int);
    final heard = <Object>[];
    final listening = app.from(table).live().listen(heard.add, onError: (Object _) => heard.add('error'));
    send('rows', {
      'key': ['n'],
      'rows': [
        {'n': 1, 'id': 'x'}
      ],
      'has_more': false
    });
    await until(() => heard.length == 1);
    send('row', {
      'row': {'n': 1, 'id': 7}
    });
    await until(() => heard.length == 2);
    await listening.cancel();
    expect(heard, [
      'error',
      [7]
    ]);
  });

  test('comparing with null only works where it means something', () {
    final column = DbTable.named('orders').column<int?>('id');
    expect(column.eq(null).condition, 'is.null');
    expect(() => column.gt(null), throwsArgumentError);
    expect(DbTable.named('x').column<DateTime>('at').gt(DateTime.utc(2027)).condition, 'gt.2027-01-01T00:00:00.000Z');
  });

  test('nothing that is logged has the key', () async {
    final app = StacShip(url: 'http://stacship.test', key: 'stacship_secret_hidden_1234567890');
    addTearDown(app.close);
    final all = '$app ${app.auth} ${app.from(DbTable.named('orders'))} ${app.files('photos')}';
    expect(all, isNot(matches('hidden|567890')));
  });
}
