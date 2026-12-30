# StacShip SDK for Dart and Flutter

[StacShip](https://github.com/stacship) is a backend that also runs your agents: a Postgres database for each project, sign-in, files, jobs, live updates, and agents in Rust. This is how a Flutter app or a Dart server uses it.

For Flutter on phones and the web, and for Dart on servers.

> **An early version.** Things may still change, and StacShip itself isn't open to everyone yet.

## Install

It isn't on pub.dev yet. Add it to your `pubspec.yaml`:

```yaml
dependencies:
  stacship:
    git: https://github.com/stacship/stacship-dart.git
```

```dart
import 'package:stacship/stacship.dart';

final app = StacShip(url: 'https://api.example.com', key: 'stacship_public_...');
```

If you use the command `stacship`, `stacship sdk dart lib/stacship` puts this SDK into your app together with a class for each of your tables. Then you don't need this package.

## Staying signed in

Give it a place for the session, for example with the package `flutter_secure_storage`:

```dart
final class SecureStore implements SessionStore {
  const SecureStore();
  static const _storage = FlutterSecureStorage();
  @override
  Future<String?> read(String name) => _storage.read(key: name);
  @override
  Future<void> write(String name, String? value) => _storage.write(key: name, value: value);
}

final app = StacShip(url: 'https://api.example.com', key: 'stacship_public_...', store: const SecureStore());

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await app.ready; // now it knows who is signed in
  runApp(const MyApp());
}
```

Without a `store`, people sign in again each time the app starts.

## Rows

```dart
final orders = DbTable.named('orders');
final id = orders.column<int>('id');
final status = orders.column<String>('status');

final page = await app.from(orders).where(status.eq('open')).order(id, desc: true).limit(20).get();
page.rows.first['title'];
final order = await app.from(orders).where(id.eq(5)).first(); // or null

await app.from(orders).insert(NewRow({'title': 'Lunch', 'price': 9}));
await app.from(orders).where(id.eq(5)).update([status.to('done')]);
await app.from(orders).where(id.eq(5)).delete();
```

Filters belong to the column: `eq`, `neq`, `gt`, `gte`, `lt`, `lte`, `like`, `ilike`, `isIn` and `notIn`. `update` and `delete` need one.

With the classes that `stacship sdk` writes, the editor knows each column and its type: `app.from(OrdersTable.rows).where(OrdersTable.status.eq(OrderStatus.open))`.

## Signing in

```dart
await app.auth.signUp(email: email); // sends a code
await app.auth.verify(email: email, code: code, password: password); // makes the account and signs in
await app.auth.signIn(email: email, password: password);
await app.auth.signInWithToken(SignInProvider.google, idToken: token);
await app.auth.signOut();
```

`app.auth.changes` is a stream that starts with who is signed in now.

## Live updates

```dart
class _OrdersState extends State<Orders> {
  final _orders = app.from(DbTable.named('orders')).live(); // not in build

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: _orders,
        builder: (_, now) => ListView(children: [for (final order in now.data ?? []) Text('${order['title']}')]),
      );
}
```

The stream has the whole list, now and after each change. After a lost connection it has everything that was missed.

## Files and agents

```dart
final photos = app.files('photos');
final photo = await photos.upload('trips/beach.jpg', bytes, type: 'image/jpeg');
Image.network(await photos.url('trips/beach.jpg'));

final run = await app.agents.start('tag-photo', input: {'photo': photo.id});
final ended = await app.agents.wait(run.id);
```

## Keys

- **A public key** belongs into the app. It gets what the project's policies allow.
- **A secret key** sees every row, so it belongs on servers only. The SDK refuses one in every Flutter app and in browsers.
- **A command or server that is done** calls `app.close()`. Otherwise Dart waits for its connections.

Every call returns its result or throws a `StacShipError` with `code`, `message`, `fix` and `status`. `fix` says what to do.

## Work on it

```bash
dart pub get
```

```bash
dart analyze --fatal-infos && dart test
```

`lib/api.dart` isn't written by hand. The SDK is developed and tested with the server in StacShip's main repository, so an accepted pull request is taken over there and comes back with the next version.

Found a security problem? Please don't open an issue. Use "Report a vulnerability" on the page "Security" of this repository.

## Licence

[MIT](LICENSE)
