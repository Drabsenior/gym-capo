import 'dart:async';

import 'package:dart_pusher_channels/dart_pusher_channels.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/env.dart';

/// Whether live updates are flowing. When they aren't, screens fall back to
/// refreshing every few seconds, so nothing depends on the socket.
enum LiveStatus { offline, connecting, live }

/// Something the server (or the other person) pushed on a channel.
class LiveEvent {
  const LiveEvent(this.name, this.data);

  /// "message.sent", "messages.read", "coaching.updated", "client-typing".
  final String name;
  final Map<String, dynamic> data;
}

/// Live updates over private channels ("coaching.3", "users.7").
///
/// An interface so widget tests can push events by hand; the real one talks
/// to Laravel Reverb, which speaks the Pusher protocol.
abstract class Live {
  Stream<LiveStatus> get status;
  LiveStatus get current;

  /// Events on a private channel. Joins on the first listener, leaves when
  /// the last one cancels.
  Stream<LiveEvent> channel(String name);

  /// A client event straight to the other subscribers ("client-typing"),
  /// without a trip through the API.
  void whisper(String channel, String event, Map<String, dynamic> data);

  /// Signing out: drop the connection and every channel.
  Future<void> close();
}

/// Laravel Reverb. Connects on first use, with settings from GET /realtime
/// (host, port, the public app key); the API signs each channel join at
/// /broadcasting/auth, so a socket can't listen to someone else's chat.
class ReverbLive implements Live {
  ReverbLive(this._dio);

  final Dio _dio;
  final _status = StreamController<LiveStatus>.broadcast();
  LiveStatus _current = LiveStatus.offline;
  PusherChannelsClient? _client;
  Future<PusherChannelsClient?>? _starting;
  final _channels = <String, _Joined>{};
  StreamSubscription<void>? _onConnected;
  StreamSubscription<PusherChannelsClientLifeCycleState>? _lifecycle;

  @override
  Stream<LiveStatus> get status => _status.stream;

  @override
  LiveStatus get current => _current;

  void _set(LiveStatus s) {
    if (s == _current) return;
    _current = s;
    _status.add(s);
  }

  Future<PusherChannelsClient?> _ensureClient() =>
      _starting ??= _start().then((c) {
        if (c == null) _starting = null; // try again next time
        return c;
      });

  Future<PusherChannelsClient?> _start() async {
    try {
      _set(LiveStatus.connecting);
      final r = await _dio.get<Map<String, dynamic>>('/realtime');
      final cfg = r.data!;
      if (cfg['enabled'] != true) {
        _set(LiveStatus.offline);
        return null;
      }
      final apiHost = Uri.parse(Env.apiBaseUrl).host;
      final options = PusherChannelsOptions.fromHost(
        scheme: cfg['scheme'] == 'https' ? 'wss' : 'ws',
        host: (cfg['host'] as String?) ?? apiHost,
        port: cfg['port'] as int,
        key: cfg['key'] as String,
        shouldSupplyMetadataQueries: true,
      );
      final client = PusherChannelsClient.websocket(
        options: options,
        // Wi-Fi drops, the server restarts: wait a moment and try again.
        connectionErrorHandler: (error, trace, refresh) {
          debugPrint('Live: $error');
          _set(LiveStatus.connecting);
          Future<void>.delayed(const Duration(seconds: 3), refresh);
        },
      );
      _lifecycle = client.lifecycleStream.listen((s) {
        _set(switch (s) {
          PusherChannelsClientLifeCycleState.establishedConnection =>
            LiveStatus.live,
          PusherChannelsClientLifeCycleState.pendingConnection ||
          PusherChannelsClientLifeCycleState.reconnecting =>
            LiveStatus.connecting,
          _ => LiveStatus.offline,
        });
      });
      // Every (re)connection is a new socket: join the channels again.
      _onConnected = client.onConnectionEstablished.listen((_) {
        for (final c in _channels.values) {
          c.channel.subscribeIfNotUnsubscribed();
        }
      });
      _client = client;
      unawaited(client.connect());
      return client;
    } catch (e) {
      debugPrint('Live: $e');
      _set(LiveStatus.offline);
      return null;
    }
  }

  @override
  Stream<LiveEvent> channel(String name) {
    late final StreamController<LiveEvent> out;
    StreamSubscription<ChannelReadEvent>? sub;
    out = StreamController<LiveEvent>(
      onListen: () async {
        final client = await _ensureClient();
        if (client == null || out.isClosed) return;
        final joined = _channels[name] ??= _Joined(
          client.privateChannel(
            'private-$name',
            authorizationDelegate: _ApiChannelAuth(_dio),
          ),
        );
        joined.listeners++;
        sub = joined.channel.bindToAll().listen((e) {
          if (e.name.startsWith('pusher')) return; // protocol chatter
          out.add(LiveEvent(e.name, e.tryGetDataAsMap() ?? const {}));
        });
        joined.channel.subscribeIfNotUnsubscribed();
      },
      onCancel: () async {
        await sub?.cancel();
        final joined = _channels[name];
        if (joined != null && --joined.listeners <= 0) {
          joined.channel.unsubscribe();
          _channels.remove(name);
        }
      },
    );
    return out.stream;
  }

  @override
  void whisper(String channel, String event, Map<String, dynamic> data) {
    _channels[channel]?.channel.trigger(eventName: event, data: data);
  }

  @override
  Future<void> close() async {
    for (final c in _channels.values) {
      c.channel.unsubscribe();
    }
    _channels.clear();
    await _onConnected?.cancel();
    await _lifecycle?.cancel();
    _client?.dispose();
    _client = null;
    _starting = null;
    _set(LiveStatus.offline);
  }
}

class _Joined {
  _Joined(this.channel);
  final PrivateChannel channel;
  int listeners = 0;
}

/// Asks the API to sign a channel join. Uses the app's Dio, so the
/// Bearer token goes along like on any other request.
class _ApiChannelAuth
    implements
        EndpointAuthorizableChannelAuthorizationDelegate<
          PrivateChannelAuthorizationData
        > {
  _ApiChannelAuth(this._dio);

  final Dio _dio;

  @override
  EndpointAuthFailedCallback? get onAuthFailed =>
      (e, _) => debugPrint('Live auth: $e');

  @override
  Future<PrivateChannelAuthorizationData> authorizationData(
    String socketId,
    String channelName,
  ) async {
    final r = await _dio.post<Map<String, dynamic>>(
      '/broadcasting/auth',
      data: {'socket_id': socketId, 'channel_name': channelName},
    );
    return PrivateChannelAuthorizationData(authKey: r.data!['auth'] as String);
  }
}
