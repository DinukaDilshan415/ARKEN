import 'package:flutter_test/flutter_test.dart';

import 'package:arken/core/utils/date_format.dart';
import 'package:arken/features/items/data/built_in_templates.dart';
import 'package:arken/features/items/domain/item_category.dart';
import 'package:arken/features/items/domain/item_template.dart';
import 'package:arken/features/items/domain/vault_item.dart';
import 'package:arken/features/items/domain/vault_overview.dart';

void main() {
  final templates = {for (final t in BuiltInTemplates.all) t.id: t};
  final now = DateTime(2026, 11, 28, 14);
  var n = 0;

  VaultItem item(
    String templateId,
    Map<String, String> fields, {
    bool deleted = false,
  }) => VaultItem(
    id: 'i${n++}',
    templateId: templateId,
    content: ItemContent(title: 'Item $n', fields: fields),
    revision: 1,
    createdAt: now,
    updatedAt: now,
    deletedAt: deleted ? now : null,
  );

  VaultOverview compute(List<VaultItem> items) =>
      VaultOverview.compute(items, templates, now: now);

  group('categories', () {
    test('every built-in template belongs to exactly one category', () {
      for (final t in BuiltInTemplates.all) {
        final owners = ItemCategories.all.where((c) => c.contains(t.id));
        expect(owners, hasLength(1), reason: t.id);
      }
    });

    test('every category template exists', () {
      for (final c in ItemCategories.all) {
        for (final id in c.templateIds) {
          expect(templates.containsKey(id), isTrue, reason: '${c.id}/$id');
        }
      }
    });

    test('counts live items per category', () {
      final o = compute([
        item('login', {}),
        item('login', {}),
        item('card', {'cardNumber': '1'}),
        item('bank', {'accountNumber': '1'}),
        item('note', {}, deleted: true),
      ]);
      expect(o.totalItems, 4);
      expect(o.categoryCounts['passwords'], 2);
      expect(o.categoryCounts['finance'], 2);
      expect(o.categoryCounts['notes'], 0);
      expect(o.categoryCounts.keys, ItemCategories.all.map((c) => c.id));
    });
  });

  group('health', () {
    test('is 100 with no passwords', () {
      expect(compute([]).healthScore, 100);
      expect(compute([item('note', {})]).healthScore, 100);
    });

    test('strong unique passwords score 100', () {
      final o = compute([
        item('login', {'password': 'vR7#qL2!mZ9x@Tc4'}),
        item('login', {'password': 'Pz8&wK3^nB6s*Hy2'}),
      ]);
      expect(o.healthScore, 100);
      expect(o.weakItemIds, isEmpty);
      expect(o.reusedItemIds, isEmpty);
    });

    test('weak passwords lower the score and are listed', () {
      final weak = item('login', {'password': 'password1'});
      final o = compute([
        item('login', {'password': 'vR7#qL2!mZ9x@Tc4'}),
        weak,
      ]);
      expect(o.weakItemIds, {weak.id});
      expect(o.healthScore, 60); // (100 + 20) / 2
    });

    test('reused passwords are flagged and penalised', () {
      final a = item('login', {'password': 'vR7#qL2!mZ9x@Tc4'});
      final b = item('wifi', {
        'networkName': 'x',
        'password': 'vR7#qL2!mZ9x@Tc4',
      });
      final o = compute([a, b]);
      expect(o.reusedItemIds, {a.id, b.id});
      expect(o.healthScore, 70);
    });

    test('bank online passwords count too; PINs do not', () {
      final o = compute([
        item('bank', {'accountNumber': '1', 'onlinePassword': 'abc'}),
        item('card', {'cardNumber': '1', 'pin': '1234'}),
      ]);
      expect(o.weakItemIds, hasLength(1));
    });

    test('trashed items are ignored', () {
      expect(
        compute([
          item('login', {'password': 'abc'}, deleted: true),
        ]).weakItemIds,
        isEmpty,
      );
    });
  });

  group('expiry', () {
    test('finds dates within 30 days, soonest first, including expired', () {
      final soon = item('vehicle', {
        'registrationNumber': 'CAB-1',
        'insuranceExpiry': '2026-12-12',
      });
      final expired = item('identity', {
        'documentNumber': 'N1',
        'expiryDate': '2026-11-20',
      });
      final far = item('document', {'expiryDate': '2027-06-01'});
      final o = compute([soon, far, expired]);
      expect(o.expiring.map((e) => e.item.id), [expired.id, soon.id]);
      expect(o.expiring.first.daysLeft, -8);
      expect(o.expiring.last.daysLeft, 14);
      expect(o.expiring.last.field.key, 'insuranceExpiry');
    });

    test('card MM/YY expires at the end of that month', () {
      final card = item('card', {'cardNumber': '1', 'expiry': '12/26'});
      final o = compute([card]);
      expect(o.expiring, hasLength(0)); // 33 days away
      final o2 = VaultOverview.compute(
        [card],
        templates,
        now: DateTime(2026, 12, 15),
      );
      expect(o2.expiring.single.daysLeft, 16);
    });

    test('non-expiry date fields are ignored', () {
      final o = compute([
        item('identity', {'documentNumber': 'N', 'issueDate': '2026-12-01'}),
      ]);
      expect(o.expiring, isEmpty);
    });
  });

  group('parseFieldDate', () {
    test('ISO dates', () {
      expect(
        parseFieldDate(FieldType.date, '2026-02-28'),
        DateTime(2026, 2, 28),
      );
      expect(parseFieldDate(FieldType.date, '2026-02-31'), isNull);
      expect(parseFieldDate(FieldType.date, '28/02/2026'), isNull);
      expect(parseFieldDate(FieldType.date, ''), isNull);
    });

    test('MM/YY', () {
      expect(
        parseFieldDate(FieldType.monthYear, '02/28'),
        DateTime(2028, 2, 29),
      );
      expect(parseFieldDate(FieldType.monthYear, '13/28'), isNull);
      expect(parseFieldDate(FieldType.monthYear, '2/28'), isNull);
    });
  });

  group('date helpers', () {
    test('format and describe', () {
      expect(formatDate(DateTime(2026, 10, 3)), '3 Oct 2026');
      expect(toIsoDate(DateTime(2026, 1, 5)), '2026-01-05');
      expect(describeExpiry(0), 'Expires today');
      expect(describeExpiry(14), 'Expires in 14 days');
      expect(describeExpiry(-1), 'Expired yesterday');
      expect(describeExpiry(-8), 'Expired 8 days ago');
      expect(greetingFor(DateTime(2026, 1, 1, 9)), 'Good morning');
      expect(greetingFor(DateTime(2026, 1, 1, 14)), 'Good afternoon');
      expect(greetingFor(DateTime(2026, 1, 1, 20)), 'Good evening');
    });
  });
}
