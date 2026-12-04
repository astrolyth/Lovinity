import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages -- comes with geolocator
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:lovinity/features/auth/domain/auth_controller.dart';
import 'package:lovinity/features/chat/domain/chat_payload.dart';
import 'package:lovinity/features/chat/domain/chat_providers.dart';
import 'package:lovinity/features/chat/domain/chat_service.dart';
import 'package:lovinity/features/chat/domain/live_location.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Gps extends GeolocatorPlatform {
  final stream = StreamController<Position>.broadcast();
  Completer<Position> first = Completer()..complete(_at(1));

  @override
  Future<bool> isLocationServiceEnabled() async => true;
  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.always;
  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) =>
      first.future;
  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) =>
      stream.stream;
}

class _Chat extends Fake implements ChatService {
  _Chat(this.selfUserId);
  @override
  final String selfUserId;
  final sent = <LocationPayload>[];
  @override
  Future<bool> sendLocation(LocationPayload p) async {
    sent.add(p);
    return true;
  }
}

Position _at(double lat) => Position(
      latitude: lat,
      longitude: 0,
      timestamp: DateTime(2026),
      accuracy: 1,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );

Session _session(String id) => Session(
      accessToken: 't',
      tokenType: 'bearer',
      user: User(
        id: id,
        appMetadata: const {},
        userMetadata: const {},
        aud: 'a',
        createdAt: '2020-01-01',
      ),
    );

void main() {
  late _Gps gps;
  late StreamController<Session?> auth;
  late Map<String, _Chat> chats;
  late ProviderContainer c;

  Future<void> signIn(String? id) async {
    auth.add(id == null ? null : _session(id));
    await pumpEventQueue();
  }

  setUp(() async {
    GeolocatorPlatform.instance = gps = _Gps();
    auth = StreamController<Session?>();
    chats = {'a': _Chat('a'), 'b': _Chat('b')};
    c = ProviderContainer(overrides: [
      authSessionProvider.overrideWith((ref) => auth.stream),
      chatServiceProvider.overrideWith(
        (ref) async => chats[ref.watch(authSessionProvider).value?.user.id],
      ),
    ]);
    c.listen(chatServiceProvider, (_, _) {});
    await signIn('a');
  });

  tearDown(() async {
    c.dispose();
    await auth.close();
    await gps.stream.close();
  });

  test('sign-out ends the share; the next account sends nothing', () async {
    expect(await c.read(liveLocationProvider.notifier).start(), isNull);
    expect(chats['a']!.sent, hasLength(1));
    expect(gps.stream.hasListener, isTrue);

    await signIn('a'); // token refresh keeps it going
    expect(c.read(liveLocationProvider), isNotNull);

    await signIn(null);
    expect(c.read(liveLocationProvider), isNull);
    expect(gps.stream.hasListener, isFalse);

    await signIn('b');
    gps.stream.add(_at(2));
    await c.read(liveLocationProvider.notifier).stop();
    await pumpEventQueue();
    expect(chats['b']!.sent, isEmpty);
  });

  test('stopping before the first fix leaves GPS off', () async {
    gps.first = Completer();
    final started = c.read(liveLocationProvider.notifier).start();
    await pumpEventQueue();
    await c.read(liveLocationProvider.notifier).stop();
    gps.first.complete(_at(1));
    await started;
    expect(gps.stream.hasListener, isFalse);
    expect(chats['a']!.sent, isEmpty);
  });
}
