// Needs a real browser: flutter test --platform chrome test/browser
@TestOn('browser')
library;

import 'package:dantara_clinic/data/offline/device_store_web.dart';
import 'package:dantara_clinic/data/offline/offline_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:web/web.dart' as web;

void main() {
  late MemoryOfflineStore old;
  TabOfflineStore open() => TabOfflineStore(old: old);

  String stored() => [
    for (final s in [web.window.localStorage, web.window.sessionStorage])
      for (var i = 0; i < s.length; i++) '${s.key(i)}=${s.getItem(s.key(i)!)}',
  ].join('\n');

  bool asksBeforeClosing() => !web.window.dispatchEvent(web.Event('beforeunload', web.EventInit(cancelable: true)));

  setUp(() {
    old = MemoryOfflineStore();
    web.window.sessionStorage.clear();
  });

  test('patient data is never left in the browser', () async {
    final store = open();
    await store.write('patient.1', 'Asha Rao');
    expect(await store.read('patient.1'), 'Asha Rao');
    expect(stored(), isNot(contains('Asha')));
    expect(await open().read('patient.1'), isNull);
    expect(asksBeforeClosing(), isFalse);
  });

  test('changes waiting to be sent survive a reload, and closing the tab asks first', () async {
    final store = open();
    await store.write(OfflineStore.outbox, '[1]');
    expect(asksBeforeClosing(), isTrue);
    expect(web.window.localStorage.getItem('dantara.offline.outbox'), isNull);

    final reloaded = open();
    expect(await reloaded.read(OfflineStore.outbox), '[1]');
    await reloaded.remove(OfflineStore.outbox);
    await store.remove(OfflineStore.outbox);
    expect(stored(), isNot(contains('[1]')));
    expect(asksBeforeClosing(), isFalse);
  });

  test('sign-out clears the tab', () async {
    final store = open();
    await store.write(OfflineStore.outbox, '[1]');
    await store.write('patient.1', 'Asha Rao');
    await store.clear();
    expect(await store.keys(), isEmpty);
    expect(web.window.sessionStorage.length, 0);
    expect(asksBeforeClosing(), isFalse);
  });

  test('what an earlier version saved: changes move to the tab, the rest is deleted', () async {
    old.values.addAll({'outbox': '[2]', 'patient.1': 'Asha Rao'});
    final store = open();
    expect(await store.read(OfflineStore.outbox), '[2]');
    expect(await store.read('patient.1'), isNull);
    expect(old.values, isEmpty);
    await store.clear();
  });
}
