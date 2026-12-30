part of '../stacship.dart';

/// Signing up, in and out, and what people do with their own account.
final class Auth {
  Auth._(this._http);

  final _Http _http;

  /// Who is signed in, as far as this app knows. Null until [StacShip.ready] is done. [load] asks the server.
  User? get user => _http.user;

  /// Who is signed in, now and whenever that changes. Each listener gets it from the start.
  Stream<User?> get changes => Stream.multi((out) async {
        await _http.ready;
        if (out.isClosed) return;
        out.add(user);
        out.onCancel = _http.onChange(() => out.add(user));
      });

  /// An access token that still works, to send to a server of your own. Null when nobody is signed in.
  Future<String?> token() => _http.token();

  /// Send a code to an address. [verify] makes the account.
  Future<CodeSent> signUp({required String email}) async => CodeSent(await _ask('/auth/sign-up', {'email': email}));

  /// Make the account with the code from the email, and sign in.
  Future<User> verify({required String email, required String code, required String password}) =>
      _begin('/auth/verify', {'email': email, 'code': code, 'password': password});

  Future<User> signIn({required String email, required String password}) =>
      _begin('/auth/sign-in', {'email': email, 'password': password});

  /// With the ID token that Google's or Apple's own package gave the app. [nonce] is what the app gave them for this
  /// sign-in, before hashing it.
  Future<User> signInWithToken(SignInProvider provider, {required String idToken, String? nonce}) => _begin(
        '/auth/sign-in/token',
        {'provider': provider, 'id_token': idToken, if (nonce != null) 'nonce': nonce},
      );

  /// Send a code for a new password. The answer is the same if there is no such account.
  Future<CodeSent> forgotPassword({required String email}) async =>
      CodeSent(await _ask('/auth/forgot-password', {'email': email}));

  /// Set a new password with the code from the email, and sign in.
  Future<User> resetPassword({required String email, required String code, required String password}) =>
      _begin('/auth/reset-password', {'email': email, 'code': code, 'password': password});

  /// Start to sign in at Google or Apple in a browser. Returns the address to open. The person comes back to
  /// [redirectUrl], which has to be one of `redirect_urls` in `[auth]`: a page of the website, or a link that opens the
  /// app. Give the whole address they came back with to [finishSignIn].
  Future<Uri> signInWith(SignInProvider provider, {required String redirectUrl}) async {
    final verifier = _randomText(32);
    final challenge = _bytesToText(sha256.convert(ascii.encode(verifier)).bytes);
    final answer = await _ask('/auth/sign-in/web', {
      'provider': provider,
      'redirect_url': redirectUrl,
      'code_challenge': challenge,
    });
    _verifier = verifier;
    // On a website, the app starts again when the person comes back...
    await _http.keep(verifier, _verifierName);

    return Uri.parse(answer['url'] as String);
  }

  static const _verifierName = '.verifier';
  String? _verifier;

  /// Sign in with the address that the person came back with. Returns null if it isn't from [signInWith]. Throws
  /// `access_denied` if the person changed their mind.
  Future<User?> finishSignIn(Uri address) async {
    final body = await _cameBack(address);

    return body == null ? null : _begin('/auth/sign-in/code', body);
  }

  /// Like [finishSignIn], but adds the account at Google or Apple to the person who is signed in already.
  Future<User?> finishAdding(Uri address, {String? password}) async {
    final body = await _cameBack(address);

    return body == null ? null : _add({...body, if (password != null) 'password': password});
  }

  Future<Map<String, String>?> _cameBack(Uri address) async {
    final {'code': code, 'error': error} = {'code': null, 'error': null, ...address.queryParameters};
    final verifier = _verifier ?? await _http.readKept(_verifierName);
    if (verifier == null || (code == null && error == null)) return null;
    _verifier = null;
    await _http.keep(null, _verifierName);
    if (code == null) {
      final message = address.queryParameters['error_description'] ?? 'The sign-in didn\'t finish.';
      throw StacShipError(ErrorCode(error!), message, 'Let the person try again.');
    }

    return {'code': code, 'code_verifier': verifier};
  }

  /// Sign out here, or [everywhere]. Here it works even without a connection, and then throws `no_connection`.
  Future<void> signOut({bool everywhere = false}) async {
    await _http.ready;
    final session = _http._session;
    await _http.save(null);
    if (session == null) return;
    final body = {'refresh_token': session.refreshToken, 'everywhere': everywhere};
    await _http.send('/auth/sign-out', method: 'POST', body: body, alone: true, repeat: true);
  }

  /// Ask the server who is signed in, with their current role.
  Future<User> load() => _keep(_http.ask('/auth/user'));

  /// Ends all other sessions of this person. Someone without a password has to have signed in just before.
  Future<SessionsEnded> changePassword({String? currentPassword, required String password}) async => SessionsEnded(
        await _http.ask(
          '/auth/user/password',
          method: 'POST',
          body: {if (currentPassword != null) 'current_password': currentPassword, 'password': password},
        ),
      );

  /// Send a code to the new address.
  Future<CodeSent> changeEmail({required String email, String? password}) async => CodeSent(
        await _http.ask(
          '/auth/user/email',
          method: 'POST',
          body: {'email': email, if (password != null) 'password': password},
        ),
      );

  Future<User> confirmEmail({required String code}) =>
      _keep(_http.ask('/auth/user/email/confirm', method: 'POST', body: {'code': code}));

  /// Add Google or Apple, with an ID token. In a browser, use [signInWith] and [finishAdding].
  Future<User> addProvider(SignInProvider provider, {required String idToken, String? nonce, String? password}) =>
      _add({
        'provider': provider,
        'id_token': idToken,
        if (nonce != null) 'nonce': nonce,
        if (password != null) 'password': password,
      });

  Future<User> removeProvider(SignInProvider provider, {String? password}) => _keep(
        _http.ask(
          '/auth/user/providers/$provider',
          method: 'DELETE',
          body: {if (password != null) 'password': password},
        ),
      );

  /// Delete the account, with the rows that point to it with `ON DELETE CASCADE`.
  Future<void> deleteAccount({String? password}) async {
    await _http.send('/auth/user', method: 'DELETE', body: {if (password != null) 'password': password});
    await _http.save(null);
  }

  Future<Map<String, dynamic>> _ask(String path, Map<String, Object?> body) =>
      _http.ask(path, method: 'POST', body: body, alone: true);

  Future<User> _begin(String path, Map<String, Object?> body) async {
    final session = _Session.begin(await _ask(path, body));
    await _http.save(session);

    return session.user;
  }

  Future<User> _add(Map<String, Object?> body) => _keep(_http.ask('/auth/user/providers', method: 'POST', body: body));

  Future<User> _keep(Future<Map<String, dynamic>> asked) async {
    final user = User(await asked);
    await _http.saveUser(user);

    return user;
  }
}

/// Everyone who has an account in the app. Only for a secret key with the scope `auth:users`.
final class People {
  People._(this._http);

  final _Http _http;

  /// The newest first. [search] finds a part of the address or an ID, [email] only the whole address.
  Future<Users> list({String? search, String? email, int? limit, int? offset}) async => Users(
      await _http.ask('/auth/users${_query({'search': search, 'email': email, 'limit': limit, 'offset': offset})}'));

  Future<User> get(String id) async => User(await _http.ask('/auth/users/${Uri.encodeComponent(id)}'));

  /// No email is sent. Without a password, they choose one with `forgotPassword`.
  Future<User> create({required String email, String? password, String? role}) async => User(
        await _http.ask(
          '/auth/users',
          method: 'POST',
          body: {'email': email, if (password != null) 'password': password, if (role != null) 'role': role},
        ),
      );

  Future<User> update(String id, {String? role, bool? blocked}) async => User(
        await _http.ask(
          '/auth/users/${Uri.encodeComponent(id)}',
          method: 'PATCH',
          body: {if (role != null) 'role': role, if (blocked != null) 'blocked': blocked},
        ),
      );

  Future<DeletedUser> delete(String id) async =>
      DeletedUser(await _http.ask('/auth/users/${Uri.encodeComponent(id)}', method: 'DELETE'));
}
