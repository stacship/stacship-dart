part of '../stacship.dart';

/// Does a job. What it returns is the job's result, and what it throws its error. [lost] is done when the result doesn't
/// count any more, because the job took too long and someone else does it.
typedef JobWork = FutureOr<Object?> Function(JobToDo job, Future<void> lost);

/// Work in the background. Only for secret keys.
final class JobQueue {
  JobQueue._(this._http, this._live);

  final _Http _http;
  final _Live _live;

  static String _at(String job) => '/jobs/${Uri.encodeComponent(job)}';

  /// Queue an agent, or one of `[jobs]`. The same [idempotencyKey] gives the same job. Higher priorities go first.
  Future<JobDetails> add(String name, {Object? input, String? idempotencyKey, DateTime? runAt, int? priority}) async =>
      JobDetails(
        await _http.ask(
          '/jobs',
          method: 'POST',
          body: {
            'name': name,
            'input': input ?? const <String, Object?>{},
            if (runAt != null) 'run_at': runAt.toUtc().toIso8601String(),
            if (priority != null) 'priority': priority,
          },
          idempotencyKey: idempotencyKey ?? _randomText(16),
        ),
      );

  Future<JobDetails> get(String job) async => JobDetails(await _http.ask(_at(job)));

  /// Wait until a job has ended, and return it. An agent's job ends when its run has started.
  Future<JobDetails> wait(String job, {Future<void>? cancel}) async {
    const ended = [JobStatus.succeeded, JobStatus.dead, JobStatus.cancelled];
    await _live._until(live(job), (now) => ended.contains(now.status), _Stop(cancel));

    return get(job);
  }

  /// The job now, and whenever its status changes. [get] has the result.
  Stream<LiveJob> live(String job) => _live._one('jobs', job, LiveJob.new);

  /// The newest first.
  Future<Jobs> list({String? name, JobStatus? status, DateTime? before, int? limit}) async => Jobs(
        await _http.ask(
          '/jobs${_query({
                'name': name,
                'status': status,
                'before': before?.toUtc().toIso8601String(),
                'limit': limit
              })}',
        ),
      );

  Future<JobDetails> cancel(String job) async => JobDetails(await _http.ask('${_at(job)}/cancel', method: 'POST'));

  /// Try a dead one again.
  Future<JobDetails> retry(String job) async => JobDetails(await _http.ask('${_at(job)}/retry', method: 'POST'));

  /// Do jobs that have no `url` in `stacship.toml`, [atOnce] at a time, until [cancel] says stop. It then waits for the
  /// ones that it has begun. A job can be done twice, so look at its `id`.
  Future<void> work(Map<String, JobWork> workers, {int atOnce = 1, Future<void>? cancel}) async {
    final stop = _Stop(cancel);
    final active = <Future<void>>{};
    while (!stop.isDone) {
      final body = {
        'names': [...workers.keys],
        'limit': min(atOnce - active.length, 20)
      };
      var jobs = <JobToDo>[];
      try {
        final answer = await _http.ask('/jobs/claim', method: 'POST', body: body);
        jobs = [for (final job in answer['jobs'] as List) JobToDo(job as Map<String, dynamic>)];
      } on StacShipError catch (error) {
        // It goes on by itself after a while without a connection, but not with a wrong key...
        if (error.status >= 400 && error.status < 500 && error.status != 429) {
          await Future.wait(active);
          rethrow;
        }
      }
      for (final job in jobs) {
        late final Future<void> done;
        done = _do(job, workers[job.name]!).whenComplete(() => active.remove(done));
        active.add(done);
      }
      if (active.length >= atOnce) {
        await Future.any(active);
      } else if (jobs.isEmpty) {
        await stop.pause(const Duration(seconds: 5)).catchError((_) {});
      }
    }
    await Future.wait(active);
  }

  Future<void> _do(JobToDo job, JobWork work) async {
    final lost = _Stop();
    Future<void> report(Map<String, Object?> how) async {
      if (lost.isDone) return;
      try {
        final body = {'attempt': job.attempt, ...how};
        await _http.send('${_at(job.id)}/complete', method: 'POST', body: body, repeat: true);
      } on StacShipError catch (error) {
        // Someone else does it now, or it's done because only the answer got lost...
        if (error.code == ErrorCode.jobConflict) return;
        _report('Nobody knows how job ${job.id} ended, so it will be tried again. $error');
      }
    }

    // Twice before the lease ends...
    final left = job.leaseUntil.difference(DateTime.now()) ~/ 3;
    final timer = Timer.periodic(left < const Duration(seconds: 1) ? const Duration(seconds: 1) : left, (_) async {
      try {
        await _http.send('${_at(job.id)}/heartbeat', method: 'POST', body: {'attempt': job.attempt}, repeat: true);
      } on StacShipError catch (error) {
        if (error.code == ErrorCode.jobConflict) lost.now();
      }
    });
    try {
      final Object? result;
      try {
        result = await work(job, lost.done);
        // Something that isn't JSON is a mistake in the work, too...
        jsonEncode(result);
      } on Object catch (error) {
        return await report({'error': '$error'});
      }
      await report({'result': result});
    } finally {
      timer.cancel();
    }
  }
}

/// How old a call may be, in seconds.
const _oldestCall = 300;

/// The job that StacShip sends to your server. Give it the [body] exactly as it came, and all [headers]. Throws
/// `signature_invalid` when the request isn't from StacShip, or is too old. [secret] is `STACSHIP_JOB_SECRET`.
JobToDo readJob({required Map<String, String> headers, required String body, required String secret}) {
  final given = {for (final MapEntry(:key, :value) in headers.entries) key.toLowerCase(): value};
  final [id, time, signatures] = [
    for (final name in ['id', 'timestamp', 'signature']) given['webhook-$name'] ?? '',
  ];
  final key = base64.decode(secret.replaceFirst('whsec_', ''));
  final right = 'v1,${base64.encode(Hmac(sha256, key).convert(utf8.encode('$id.$time.$body')).bytes)}';
  final age = DateTime.now().millisecondsSinceEpoch / 1000 - (int.tryParse(time) ?? 0);
  if (!signatures.split(' ').any((signature) => _isSame(signature, right)) || age.abs() >= _oldestCall) {
    throw const StacShipError(
      ErrorCode.signatureInvalid,
      'This call isn\'t from StacShip, or it\'s too old.',
      'Answer with 401. If StacShip did send it, check STACSHIP_JOB_SECRET.',
      status: 401,
    );
  }

  return JobToDo(jsonDecode(body) as Map<String, dynamic>);
}

/// Takes as long for a wrong one as for a right one, so that nobody can guess it piece by piece.
bool _isSame(String a, String b) {
  if (a.length != b.length) return false;
  var difference = 0;
  for (var i = 0; i < a.length; i++) {
    difference |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
  }

  return difference == 0;
}
