import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lovinity/features/auth/domain/auth_controller.dart';
import 'package:lovinity/features/widget/data/widget_snapshot.dart';
import 'package:lovinity/features/widget/domain/widget_providers.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Bridge implements WidgetBridge {
  int clears = 0;
  @override
  Future<void> publish(WidgetSnapshot snapshot) async {}
  @override
  Future<void> clear() async => clears++;
}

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
  test('clears on sign-out and account switch, not on restore or refresh',
      () async {
    final auth = StreamController<Session?>();
    final bridge = _Bridge();
    final c = ProviderContainer(overrides: [
      authSessionProvider.overrideWith((ref) => auth.stream),
      widgetBridgeProvider.overrideWithValue(bridge),
    ]);
    addTearDown(() async {
      c.dispose();
      await auth.close();
    });
    c.listen(widgetAccountGuardProvider, (_, _) {});
    Future<int> after(Session? s) async {
      auth.add(s);
      await Future<void>.delayed(Duration.zero);
      return bridge.clears;
    }

    expect(bridge.clears, 0); // session still loading
    expect(await after(_session('a')), 0);
    expect(await after(_session('a')), 0);
    expect(await after(null), 1);
    expect(await after(_session('b')), 1);
    expect(await after(_session('c')), 2);
  });
}
