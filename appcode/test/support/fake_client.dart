import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

typedef Heard = void Function(Map<String, dynamic>);

class FakeChannel implements RealtimeChannel {
  final heard = <String, Heard>{};
  final told = <(String, Map<String, dynamic>)>[];

  @override
  RealtimeChannel onBroadcast({
    required String event,
    required void Function(Map<String, dynamic> payload) callback,
  }) {
    heard[event] = callback;
    return this;
  }

  @override
  RealtimeChannel onPostgresChanges({
    required PostgresChangeEvent event,
    String? schema,
    String? table,
    PostgresChangeFilter? filter,
    List<PostgresChangeFilter>? filters,
    List<String>? select,
    required void Function(PostgresChangePayload payload) callback,
  }) => this;

  @override
  RealtimeChannel subscribe([
    void Function(RealtimeSubscribeStatus status, Object? error)? callback,
    Duration? timeout,
  ]) => this;

  @override
  Future<ChannelResponse> sendBroadcastMessage({
    required String event,
    required Map<String, dynamic> payload,
  }) async {
    told.add((event, payload));
    return ChannelResponse.ok;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeAuth implements GoTrueClient {
  @override
  User? get currentUser => const User(
        id: 'me',
        appMetadata: {},
        userMetadata: {},
        aud: '',
        createdAt: '',
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeClient implements SupabaseClient {
  final live = FakeChannel();

  @override
  GoTrueClient get auth => FakeAuth();

  @override
  RealtimeChannel channel(
    String name, {
    RealtimeChannelConfig opts = const RealtimeChannelConfig(),
  }) => live;

  @override
  Future<String> removeChannel(RealtimeChannel channel) async => 'ok';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Keeps what was asked of the database, and answers nothing or an error.
class RecordingClient extends FakeClient {
  RecordingClient({this.failing = const {}});

  /// The error each named database function answers with.
  final Map<String, PostgrestException> failing;
  final asked = <(String, Object?)>[];

  @override
  FunctionsClient get functions => _FakeFunctions(asked);

  @override
  PostgrestFilterBuilder<T> rpc<T>(
    String fn, {
    Map<String, dynamic>? params,
    dynamic get = false,
  }) {
    asked.add((fn, params));
    return _Answer<T>(failing[fn]);
  }

  @override
  SupabaseQueryBuilder from(String table) => _FakeTable(table, asked);
}

class _Answer<T> implements PostgrestFilterBuilder<T> {
  _Answer([this.error]);

  final Object? error;

  @override
  PostgrestFilterBuilder<T> eq(String column, Object value) => this;

  @override
  Future<U> then<U>(
    FutureOr<U> Function(T value) onValue, {
    Function? onError,
  }) =>
      (error == null ? Future<T>.value(null as T) : Future<T>.error(error!))
          .then(onValue, onError: onError);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeTable implements SupabaseQueryBuilder {
  _FakeTable(this.table, this.asked);

  final String table;
  final List<(String, Object?)> asked;

  @override
  PostgrestFilterBuilder<dynamic> update(
    Map<dynamic, dynamic> values, {
    bool defaultToNull = true,
  }) {
    asked.add(('update $table', values));
    return _Answer<dynamic>();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeFunctions implements FunctionsClient {
  _FakeFunctions(this.asked);

  final List<(String, Object?)> asked;

  @override
  Future<FunctionResponse> invoke(
    String functionName, {
    Map<String, String>? headers,
    Object? body,
    Iterable<Object>? files,
    Map<String, dynamic>? queryParameters,
    HttpMethod method = HttpMethod.post,
    String? region,
    Future<void>? abortSignal,
  }) async {
    asked.add((functionName, body));
    return FunctionResponse(status: 200);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
