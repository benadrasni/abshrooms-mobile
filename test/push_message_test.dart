import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:whats_that_mushroom/data/repository.dart';
import 'package:whats_that_mushroom/shell/push.dart';
import 'package:whats_that_mushroom/shell/push_message.dart';

void main() {
  test('a dated list path and lists_custom/new open New in the book', () {
    expect(
      notificationPathOpensNewInBook('lists_custom/2026-10-27/list'),
      isTrue,
    );
    expect(notificationPathOpensNewInBook('/lists_custom/2026-10-27'), isTrue);
    expect(notificationPathOpensNewInBook('lists_custom/new'), isTrue);
    expect(
      notificationPathOpensNewInBook('lists_custom/new/2026-10-27'),
      isTrue,
    );
    expect(notificationPathOpensNewInBook('new'), isFalse);
    expect(
      notificationPathOpensNewInBook('lists_custom/2026-10-27/extra'),
      isFalse,
    );
  });

  test('the list id is the last path segment', () {
    expect(
      notificationListId('/curated_lists/deadly-poisonous'),
      'deadly-poisonous',
    );
    expect(notificationListId('deadly-poisonous'), 'deadly-poisonous');
    expect(notificationListId('///'), isNull);
  });

  test('list, plant, and browse payloads pick a destination', () {
    expect(
      pushDestination(
        PushNotice.fromData({
          'action': 'list',
          'path': 'lists_custom/2026-10-27/list',
        }),
      ),
      isA<PushNewInBook>(),
    );
    expect(
      pushDestination(
        PushNotice.fromData({
          'action': 'list',
          'path': 'curated_lists/us-state-mushrooms',
        }),
      ),
      isA<PushCuratedList>().having(
        (dest) => dest.id,
        'id',
        'us-state-mushrooms',
      ),
    );
    expect(
      pushDestination(PushNotice.fromData({'action': 'list', 'path': ''})),
      isA<PushNowhere>(),
    );
    expect(
      pushDestination(
        PushNotice.fromData({'action': 'plant', 'name': ' Boletus edulis '}),
      ),
      isA<PushSpecies>().having((dest) => dest.name, 'name', 'Boletus edulis'),
    );
    expect(
      pushDestination(PushNotice.fromData({'action': 'plant', 'name': '  '})),
      isA<PushNowhere>(),
    );
    final link = pushDestination(
      PushNotice.fromData({
        'action': 'browse',
        'uri': 'https://whatsthatmushroom.com',
      }),
    );
    expect(link, isA<PushLink>());
    expect((link as PushLink).uri.toString(), 'https://whatsthatmushroom.com');
    expect(
      pushDestination(
        PushNotice.fromData({'action': 'browse', 'uri': 'not a link'}),
      ),
      isA<PushNowhere>(),
    );
    expect(
      pushDestination(
        PushNotice.fromData({
          'action': 'browse',
          'uri': 'http://whatsthatmushroom.com/mushroom',
        }),
      ),
      isA<PushLink>(),
    );
    for (final uri in [
      'tel:+421900000000',
      'sms:+421900000000',
      'file:///tmp/note',
      'intent://scan/#Intent;scheme=https;end',
      'javascript:alert(1)',
      'https://',
      'https:///mushroom',
      'whatsthatmushroom.com',
    ]) {
      expect(
        pushDestination(PushNotice.fromData({'action': 'browse', 'uri': uri})),
        isA<PushNowhere>(),
        reason: uri,
      );
    }
    expect(
      pushDestination(PushNotice.fromData({'action': 1})),
      isA<PushNowhere>(),
    );
  });

  test('the notice title prefers the notification payload', () {
    final notice = PushNotice.fromData({
      'title': 'data',
      'body': 'data body',
      'action': 'plant',
    }, title: 'banner');
    expect(notice.title, 'banner');
    expect(notice.body, 'data body');
    expect(
      PushNotice.fromData({'title': '  ', 'action': 'list'}).title,
      isNull,
    );
  });

  test('zh-hans leaves legacy notifications-zh_CN once and remembers topic', () async {
    String? stored;
    final left = <String>[];
    final joined = <String>[];
    final push = GuidePush(
      navigatorKey: GlobalKey<NavigatorState>(),
      catalog: CatalogRepository(),
      language: 'zh-hans',
      readStoredTopic: () async => stored,
      writeStoredTopic: (topic) async => stored = topic,
      unsubscribeTopic: (topic) async => left.add(topic),
      subscribeTopic: (topic) async => joined.add(topic),
    );

    await push.setLanguage('zh-hans');
    expect(left, ['notifications-zh_CN']);
    expect(joined, ['notifications-zh-hans']);
    expect(stored, 'notifications-zh-hans');

    // A fresh session with the stored topic does not unsubscribe zh_CN again.
    left.clear();
    joined.clear();
    final restarted = GuidePush(
      navigatorKey: GlobalKey<NavigatorState>(),
      catalog: CatalogRepository(),
      language: 'zh-hans',
      readStoredTopic: () async => stored,
      writeStoredTopic: (topic) async => stored = topic,
      unsubscribeTopic: (topic) async => left.add(topic),
      subscribeTopic: (topic) async => joined.add(topic),
    );
    await restarted.setLanguage('zh-hans');
    expect(left, isEmpty);
    expect(joined, ['notifications-zh-hans']);

    // Switching language across restarts leaves the stored previous topic.
    left.clear();
    joined.clear();
    final switched = GuidePush(
      navigatorKey: GlobalKey<NavigatorState>(),
      catalog: CatalogRepository(),
      language: 'sk',
      readStoredTopic: () async => stored,
      writeStoredTopic: (topic) async => stored = topic,
      unsubscribeTopic: (topic) async => left.add(topic),
      subscribeTopic: (topic) async => joined.add(topic),
    );
    await switched.setLanguage('sk');
    expect(left, ['notifications-zh-hans']);
    expect(joined, ['notifications-sk']);
    expect(stored, 'notifications-sk');
  });

  test('failed legacy unsubscribe retries on next launch', () async {
    String? stored;
    final left = <String>[];
    var failOnce = true;
    GuidePush makePush() => GuidePush(
      navigatorKey: GlobalKey<NavigatorState>(),
      catalog: CatalogRepository(),
      language: 'zh-hans',
      readStoredTopic: () async => stored,
      writeStoredTopic: (topic) async => stored = topic,
      unsubscribeTopic: (topic) async {
        left.add(topic);
        if (failOnce) {
          failOnce = false;
          throw StateError('offline');
        }
      },
      subscribeTopic: (_) async {},
    );

    await makePush().setLanguage('zh-hans');
    expect(left, ['notifications-zh_CN']);
    expect(stored, 'notifications-zh_CN');

    await makePush().setLanguage('zh-hans');
    expect(left, ['notifications-zh_CN', 'notifications-zh_CN']);
    expect(stored, 'notifications-zh-hans');
  });

  test(
    'failed legacy unsubscribe retries when language changes in same session',
    () async {
      String? stored;
      final left = <String>[];
      final joined = <String>[];
      var failOnce = true;
      final push = GuidePush(
        navigatorKey: GlobalKey<NavigatorState>(),
        catalog: CatalogRepository(),
        language: 'zh-hans',
        readStoredTopic: () async => stored,
        writeStoredTopic: (topic) async => stored = topic,
        unsubscribeTopic: (topic) async {
          left.add(topic);
          if (failOnce) {
            failOnce = false;
            throw StateError('offline');
          }
        },
        subscribeTopic: (topic) async => joined.add(topic),
      );

      await push.setLanguage('zh-hans');
      expect(left, ['notifications-zh_CN']);
      expect(joined, ['notifications-zh-hans']);
      expect(stored, 'notifications-zh_CN');

      left.clear();
      joined.clear();
      await push.setLanguage('en');
      expect(left, ['notifications-zh_CN', 'notifications-zh-hans']);
      expect(joined, ['notifications-en']);
      expect(stored, 'notifications-en');
    },
  );

  test(
    'failed legacy unsubscribe retries on next launch after language changes',
    () async {
      String? stored;
      final left = <String>[];
      final joined = <String>[];
      var offline = true;
      GuidePush makePush(String language) => GuidePush(
        navigatorKey: GlobalKey<NavigatorState>(),
        catalog: CatalogRepository(),
        language: language,
        readStoredTopic: () async => stored,
        writeStoredTopic: (topic) async => stored = topic,
        unsubscribeTopic: (topic) async {
          left.add(topic);
          if (offline) throw StateError('offline');
        },
        subscribeTopic: (topic) async {
          if (offline) throw StateError('offline');
          joined.add(topic);
        },
      );

      final first = makePush('zh-hans');
      await first.setLanguage('zh-hans');
      await first.setLanguage('en');
      expect(left, ['notifications-zh_CN', 'notifications-zh_CN']);
      expect(joined, isEmpty);
      expect(stored, 'notifications-zh_CN');

      offline = false;
      left.clear();
      await makePush('en').setLanguage('en');
      expect(left, ['notifications-zh_CN']);
      expect(joined, ['notifications-en']);
      expect(stored, 'notifications-en');
    },
  );
}
