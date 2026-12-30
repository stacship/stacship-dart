part of '../stacship.dart';

/// Starts agents and follows their runs.
final class Agents {
  Agents._(this._http, this._live);

  final _Http _http;
  final _Live _live;

  static String _at(String run) => '/runs/${Uri.encodeComponent(run)}';

  /// Start an agent. The run goes on in the backend, also when the app closes. The same [idempotencyKey] gives the same
  /// run, so use one of your own if the app could start it again for the same reason.
  ///
  /// With a secret key, `as: 'public'` gives the run the permissions of a public key.
  Future<RunDetails> start(String agent, {Object? input, String? idempotencyKey, String? as}) async => RunDetails(
        await _http.ask(
          '/agents/${Uri.encodeComponent(agent)}/runs',
          method: 'POST',
          body: {'input': input ?? const <String, Object?>{}, if (as != null) 'as': as},
          idempotencyKey: idempotencyKey ?? _randomText(16),
        ),
      );

  Future<RunDetails> get(String run) async => RunDetails(await _http.ask(_at(run)));

  /// Wait until a run has ended, however long that takes, and return it. Its `status` says whether it worked.
  Future<RunDetails> wait(String run, {Future<void>? cancel}) async {
    const ended = [RunStatus.completed, RunStatus.failed, RunStatus.cancelled];
    await _live._until(live(run), (now) => ended.contains(now.status), _Stop(cancel));

    return get(run);
  }

  /// The run now, and whenever its status changes. [get] has the result.
  Stream<LiveRun> live(String run) => _live._one('runs', run, LiveRun.new);

  /// The newest first.
  Future<Runs> list({String? agent, RunStatus? status, DateTime? before, int? limit}) async => Runs(
        await _http.ask(
          '/runs${_query({
                'agent': agent,
                'status': status,
                'before': before?.toUtc().toIso8601String(),
                'limit': limit
              })}',
        ),
      );

  Future<RunDetails> cancel(String run) async => RunDetails(await _http.ask('${_at(run)}/cancel', method: 'POST'));

  /// Continue a failed run with the step that failed. Only with a secret key.
  Future<RunDetails> retry(String run) async => RunDetails(await _http.ask('${_at(run)}/retry', method: 'POST'));

  /// What happened in a run. Only with a secret key.
  Future<RunEvents> events(String run, {int? after, String? kind, int? limit}) async =>
      RunEvents(await _http.ask('${_at(run)}/events${_query({'after': after, 'kind': kind, 'limit': limit})}'));

  /// Answer what an agent asks a person. Only with a secret key that has the scope `agents:approve`.
  Future<RunDetails> decide(String run, String approval, {required bool approved, String? reason}) async => RunDetails(
        await _http.ask(
          '${_at(run)}/approvals/${Uri.encodeComponent(approval)}',
          method: 'POST',
          body: {'approved': approved, if (reason != null) 'reason': reason},
        ),
      );
}
