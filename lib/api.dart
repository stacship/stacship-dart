// Made from the description of StacShip's API. Don't edit this file.
// dart format off
// ignore_for_file: type=lint

/// What programs decide on. New codes can be added, so handle ones you don't know by their status.
extension type const ErrorCode(String value) implements String {
  static const invalidRequest = ErrorCode('invalid_request');
  static const invalidBody = ErrorCode('invalid_body');
  static const invalidQuery = ErrorCode('invalid_query');
  static const invalidValue = ErrorCode('invalid_value');
  static const columnNotFound = ErrorCode('column_not_found');
  static const filterRequired = ErrorCode('filter_required');
  static const answerTooLarge = ErrorCode('answer_too_large');
  static const queryTimeout = ErrorCode('query_timeout');
  static const refusedByDatabase = ErrorCode('refused_by_database');
  static const readOnly = ErrorCode('read_only');
  static const invalidFiles = ErrorCode('invalid_files');
  static const sqlFailed = ErrorCode('sql_failed');
  static const loginExpired = ErrorCode('login_expired');
  static const signInFailed = ErrorCode('sign_in_failed');
  static const codeInvalid = ErrorCode('code_invalid');
  static const fileTooLarge = ErrorCode('file_too_large');
  static const fileTypeRefused = ErrorCode('file_type_refused');
  static const keyMissing = ErrorCode('key_missing');
  static const keyInvalid = ErrorCode('key_invalid');
  static const tokenInvalid = ErrorCode('token_invalid');
  static const signatureInvalid = ErrorCode('signature_invalid');
  static const scopeMissing = ErrorCode('scope_missing');
  static const permissionDenied = ErrorCode('permission_denied');
  static const recentSignInRequired = ErrorCode('recent_sign_in_required');
  static const emailNotConfirmed = ErrorCode('email_not_confirmed');
  static const projectSuspended = ErrorCode('project_suspended');
  static const projectDeleted = ErrorCode('project_deleted');
  static const notFound = ErrorCode('not_found');
  static const tableNotFound = ErrorCode('table_not_found');
  static const bucketNotFound = ErrorCode('bucket_not_found');
  static const methodNotAllowed = ErrorCode('method_not_allowed');
  static const alreadyExists = ErrorCode('already_exists');
  static const referenceConflict = ErrorCode('reference_conflict');
  static const writeConflict = ErrorCode('write_conflict');
  static const migrationChanged = ErrorCode('migration_changed');
  static const migrationMissing = ErrorCode('migration_missing');
  static const projectNotReady = ErrorCode('project_not_ready');
  static const agentsNotReady = ErrorCode('agents_not_ready');
  static const runConflict = ErrorCode('run_conflict');
  static const jobConflict = ErrorCode('job_conflict');
  static const storageFull = ErrorCode('storage_full');
  static const databaseFull = ErrorCode('database_full');
  static const limitReached = ErrorCode('limit_reached');
  static const uploadIncomplete = ErrorCode('upload_incomplete');
  static const restoreRunning = ErrorCode('restore_running');
  static const bodyTooLarge = ErrorCode('body_too_large');
  static const rateLimited = ErrorCode('rate_limited');
  static const serverError = ErrorCode('server_error');
  static const projectBusy = ErrorCode('project_busy');
  static const tableLocked = ErrorCode('table_locked');
  static const providerUnreachable = ErrorCode('provider_unreachable');
  static const storageUnreachable = ErrorCode('storage_unreachable');
  static const noConnection = ErrorCode('no_connection');
  static const signedOut = ErrorCode('signed_out');
  static const secretKeyInApp = ErrorCode('secret_key_in_app');
  static const cancelled = ErrorCode('cancelled');
}

extension type const CodeSent(Map<String, dynamic> json) {
  /// The address as it's saved, in small letters.
  String get email => json['email'] as String;
  /// Seconds until the code expires.
  int get expiresIn => json['expires_in'] as int;
}

extension type const SessionsEnded(Map<String, dynamic> json) {
  int get sessionsEnded => json['sessions_ended'] as int;
}

extension type const DeletedUser(Map<String, dynamic> json) {
  /// The ID the user had.
  String get deleted => json['deleted'] as String;
}

extension type const Users(Map<String, dynamic> json) {
  List<User> get users => [for (final item in json['users'] as List) User(item as Map<String, dynamic>)];
  /// How many there are on all pages.
  int get total => json['total'] as int;
}

extension type const Files(Map<String, dynamic> json) {
  List<StoredFile> get files => [for (final item in json['files'] as List) StoredFile(item as Map<String, dynamic>)];
  /// Send this as `after` to get the files after these. Null at the end.
  String? get next => json['next'] as String?;
}

extension type const DeletedFile(Map<String, dynamic> json) {
  /// The ID the file had.
  String get deleted => json['deleted'] as String;
}

extension type const Runs(Map<String, dynamic> json) {
  List<Run> get runs => [for (final item in json['runs'] as List) Run(item as Map<String, dynamic>)];
  bool get hasMore => json['has_more'] as bool;
}

/// With a public key or a user's token, only the required properties.
extension type const RunDetails(Map<String, dynamic> json) {
  String get id => json['id'] as String;
  String get agent => json['agent'] as String;
  /// The version of the agents. A run stays on the one it started with.
  int? get version => json['version'] as int?;
  RunStatus get status => RunStatus(json['status'] as String);
  /// Whose permissions the run has in the database and for files. An agent with `skip_policies` can always do everything. One of `public`, `user`, `service`.
  String? get as => json['as'] as String?;
  /// The user who started it.
  String? get userId => json['user_id'] as String?;
  /// The key that started it, or `job` and the ID of the job that did.
  String? get keyName => json['key_name'] as String?;
  DateTime get createdAt => DateTime.parse(json['created_at'] as String);
  DateTime? get finishedAt => json['finished_at'] == null ? null : DateTime.parse(json['finished_at'] as String);
  /// What it started with.
  Object? get input => json['input'];
  /// What the agent returned. Null until it completes.
  Object? get output => json['output'];
  /// Why it failed or who cancelled it.
  String? get error => json['error'] as String?;
  List<RunStep>? get steps => json['steps'] == null ? null : [for (final item in json['steps'] as List) RunStep(item as Map<String, dynamic>)];
  /// What the agent asked a person, in order.
  List<Approval>? get approvals => json['approvals'] == null ? null : [for (final item in json['approvals'] as List) Approval(item as Map<String, dynamic>)];
  /// The run's page in the dashboard, where the team watches it and decides what it asks.
  String? get url => json['url'] as String?;
}

extension type const RunEvents(Map<String, dynamic> json) {
  List<RunEvent> get events => [for (final item in json['events'] as List) RunEvent(item as Map<String, dynamic>)];
  bool get hasMore => json['has_more'] as bool;
}

extension type const Jobs(Map<String, dynamic> json) {
  List<Job> get jobs => [for (final item in json['jobs'] as List) Job(item as Map<String, dynamic>)];
  bool get hasMore => json['has_more'] as bool;
}

extension type const JobDetails(Map<String, dynamic> json) {
  String get id => json['id'] as String;
  /// An agent, or one of `[jobs]`.
  String get name => json['name'] as String;
  JobStatus get status => JobStatus(json['status'] as String);
  int get priority => json['priority'] as int;
  /// How often it was started.
  int get attempts => json['attempts'] as int;
  /// After that many failed attempts, it's `dead`.
  int get maxAttempts => json['max_attempts'] as int;
  /// When it may start. After a failed attempt, when it's tried again.
  DateTime get runAt => DateTime.parse(json['run_at'] as String);
  /// Until when whoever does it has to report.
  DateTime? get leaseUntil => json['lease_until'] == null ? null : DateTime.parse(json['lease_until'] as String);
  /// Why the last attempt failed.
  String? get error => json['error'] as String?;
  /// The run that an agent's job started.
  String? get run => json['run'] as String?;
  /// The user whose permissions an agent gets. Null for a server, or for anyone with the public key.
  String? get userId => json['user_id'] as String?;
  JobStarter get startedBy => JobStarter(json['started_by'] as Map<String, dynamic>);
  DateTime get createdAt => DateTime.parse(json['created_at'] as String);
  DateTime? get finishedAt => json['finished_at'] == null ? null : DateTime.parse(json['finished_at'] as String);
  /// What it was queued with.
  Object? get input => json['input'];
  /// What the server or worker answered: JSON, or a text. Null if there is none, or if it was larger than 256 KB.
  Object? get result => json['result'];
  List<JobAttempt> get tries => [for (final item in json['tries'] as List) JobAttempt(item as Map<String, dynamic>)];
}

/// What a worker gets, and also the body that StacShip sends to your server. There, the header `webhook-id` has the job's ID, and `webhook-signature` proves that it's from StacShip, in the format of Standard Webhooks.
extension type const JobToDo(Map<String, dynamic> json) {
  /// The same for every attempt.
  String get id => json['id'] as String;
  String get name => json['name'] as String;
  /// Send it back with each report.
  int get attempt => json['attempt'] as int;
  /// Report or send a heartbeat before this.
  DateTime get leaseUntil => DateTime.parse(json['lease_until'] as String);
  /// What it was queued with.
  Object? get input => json['input'];
}

/// The event `run`. `GET /runs/{run}` has the result.
extension type const LiveRun(Map<String, dynamic> json) {
  String get id => json['id'] as String;
  String get agent => json['agent'] as String;
  RunStatus get status => RunStatus(json['status'] as String);
  DateTime get createdAt => DateTime.parse(json['created_at'] as String);
  DateTime? get finishedAt => json['finished_at'] == null ? null : DateTime.parse(json['finished_at'] as String);
}

/// The event `job`. `GET /jobs/{job}` has the result.
extension type const LiveJob(Map<String, dynamic> json) {
  String get id => json['id'] as String;
  String get name => json['name'] as String;
  JobStatus get status => JobStatus(json['status'] as String);
  int get attempts => json['attempts'] as int;
  String? get error => json['error'] as String?;
  /// The run that an agent's job started.
  String? get run => json['run'] as String?;
  DateTime? get finishedAt => json['finished_at'] == null ? null : DateTime.parse(json['finished_at'] as String);
}

extension type const User(Map<String, dynamic> json) {
  String get id => json['id'] as String;
  String get email => json['email'] as String;
  String get role => json['role'] as String;
  bool get blocked => json['blocked'] as bool;
  /// Whether they can sign in with a password.
  bool get hasPassword => json['has_password'] as bool;
  /// What else they sign in with.
  List<SignInProvider> get providers => [for (final item in json['providers'] as List) SignInProvider(item as String)];
  DateTime get createdAt => DateTime.parse(json['created_at'] as String);
}

extension type const StoredFile(Map<String, dynamic> json) {
  /// Stays the same when the file is replaced. Your tables can point to it with `REFERENCES storage.files(id)`.
  String get id => json['id'] as String;
  String get bucket => json['bucket'] as String;
  String get path => json['path'] as String;
  /// The user who uploaded it. Null for a key.
  String? get owner => json['owner'] as String?;
  int get size => json['size'] as int;
  String get type => json['type'] as String;
  DateTime get createdAt => DateTime.parse(json['created_at'] as String);
  DateTime get updatedAt => DateTime.parse(json['updated_at'] as String);
  /// Reads the file without a key. Null when its content is missing.
  String? get url => json['url'] as String?;
  /// Null when the address lasts, as in public buckets.
  DateTime? get urlExpiresAt => json['url_expires_at'] == null ? null : DateTime.parse(json['url_expires_at'] as String);
}

/// With a user's token, only the required properties.
extension type const Run(Map<String, dynamic> json) {
  String get id => json['id'] as String;
  String get agent => json['agent'] as String;
  /// The version of the agents. A run stays on the one it started with.
  int? get version => json['version'] as int?;
  RunStatus get status => RunStatus(json['status'] as String);
  /// Whose permissions the run has in the database and for files. An agent with `skip_policies` can always do everything. One of `public`, `user`, `service`.
  String? get as => json['as'] as String?;
  /// The user who started it.
  String? get userId => json['user_id'] as String?;
  /// The key that started it, or `job` and the ID of the job that did.
  String? get keyName => json['key_name'] as String?;
  DateTime get createdAt => DateTime.parse(json['created_at'] as String);
  DateTime? get finishedAt => json['finished_at'] == null ? null : DateTime.parse(json['finished_at'] as String);
}

/// A run is `waiting` while it sleeps, waits for its turn or for approval, or tries a step again later.
extension type const RunStatus(String value) implements String {
  static const pending = RunStatus('pending');
  static const running = RunStatus('running');
  static const waiting = RunStatus('waiting');
  static const completed = RunStatus('completed');
  static const failed = RunStatus('failed');
  static const cancelled = RunStatus('cancelled');
}

extension type const RunStep(Map<String, dynamic> json) {
  String get name => json['name'] as String;
  /// One of `step`, `sleep`, `approval`.
  String get kind => json['kind'] as String;
  /// One of `pending`, `completed`, `failed`.
  String get status => json['status'] as String;
  int get tries => json['tries'] as int;
  /// Of the last try.
  String? get error => json['error'] as String?;
  /// When a sleep ends, or a step is tried again.
  DateTime? get wakeAt => json['wake_at'] == null ? null : DateTime.parse(json['wake_at'] as String);
  DateTime get startedAt => DateTime.parse(json['started_at'] as String);
  DateTime? get finishedAt => json['finished_at'] == null ? null : DateTime.parse(json['finished_at'] as String);
}

extension type const Approval(Map<String, dynamic> json) {
  String get name => json['name'] as String;
  /// What the agent wants to do.
  Object? get details => json['details'];
  /// Null until someone decides.
  bool? get approved => json['approved'] as bool?;
  String? get reason => json['reason'] as String?;
  /// The name of the key or person that sent the decision.
  String? get decidedBy => json['decided_by'] as String?;
}

extension type const RunEvent(Map<String, dynamic> json) {
  /// Null for `status`, and for an `ended` that wasn't saved.
  int? get id => json['id'] as int?;
  /// `status` only comes while watching: at the start and when the run's status changes. A `step_started` with a higher `try` means that the step was interrupted: `text` since its last `model_answered` no longer counts, because the model writes it again. One of `step_started`, `step_finished`, `step_failed`, `text`, `model_answered`, `log`, `sleeping`, `approval_asked`, `approval_decided`, `ended`, `status`.
  String get kind => json['kind'] as String;
  /// `step_started`: `name`, `try`. `step_finished`: `name`. `step_failed`: `name`, `error`. `text`: `text`, the next part of what a model writes. `model_answered`: `model`, `input_tokens`, `output_tokens`, `cost` in US dollars or null. `log`: `message`. `sleeping`: `until`. `approval_asked`: `name`, `details`. `approval_decided`: `name`, `approved`, `reason`, `by`. `ended`: `status`, `reason`. `status`: `status`.
  Map<String, dynamic> get data => json['data'] as Map<String, dynamic>;
  DateTime get at => DateTime.parse(json['at'] as String);
}

extension type const Job(Map<String, dynamic> json) {
  String get id => json['id'] as String;
  /// An agent, or one of `[jobs]`.
  String get name => json['name'] as String;
  JobStatus get status => JobStatus(json['status'] as String);
  int get priority => json['priority'] as int;
  /// How often it was started.
  int get attempts => json['attempts'] as int;
  /// After that many failed attempts, it's `dead`.
  int get maxAttempts => json['max_attempts'] as int;
  /// When it may start. After a failed attempt, when it's tried again.
  DateTime get runAt => DateTime.parse(json['run_at'] as String);
  /// Until when whoever does it has to report.
  DateTime? get leaseUntil => json['lease_until'] == null ? null : DateTime.parse(json['lease_until'] as String);
  /// Why the last attempt failed.
  String? get error => json['error'] as String?;
  /// The run that an agent's job started.
  String? get run => json['run'] as String?;
  /// The user whose permissions an agent gets. Null for a server, or for anyone with the public key.
  String? get userId => json['user_id'] as String?;
  JobStarter get startedBy => JobStarter(json['started_by'] as Map<String, dynamic>);
  DateTime get createdAt => DateTime.parse(json['created_at'] as String);
  DateTime? get finishedAt => json['finished_at'] == null ? null : DateTime.parse(json['finished_at'] as String);
}

/// A failed attempt puts a job back to `queued`, and the last one makes it `dead`.
extension type const JobStatus(String value) implements String {
  static const queued = JobStatus('queued');
  static const running = JobStatus('running');
  static const succeeded = JobStatus('succeeded');
  static const dead = JobStatus('dead');
  static const cancelled = JobStatus('cancelled');
}

extension type const JobStarter(Map<String, dynamic> json) {
  /// `change` is one of `[changes]`, and `sql` the function `stacship.start()` in the project's own SQL. One of `key`, `run`, `schedule`, `webhook`, `change`, `sql`.
  String get kind => json['kind'] as String;
  /// The name of the key, schedule, webhook or change, or the ID of the run that called `run.start()`.
  String get name => json['name'] as String;
}

extension type const JobAttempt(Map<String, dynamic> json) {
  int get attempt => json['attempt'] as int;
  DateTime get startedAt => DateTime.parse(json['started_at'] as String);
  DateTime? get finishedAt => json['finished_at'] == null ? null : DateTime.parse(json['finished_at'] as String);
  /// Null while it runs. `lease_expired` means that nobody reported in time. One of `succeeded`, `failed`, `timed_out`, `lease_expired`.
  String? get outcome => json['outcome'] as String?;
  String? get error => json['error'] as String?;
}

/// Who else can say who someone is.
extension type const SignInProvider(String value) implements String {
  static const google = SignInProvider('google');
  static const apple = SignInProvider('apple');
}
