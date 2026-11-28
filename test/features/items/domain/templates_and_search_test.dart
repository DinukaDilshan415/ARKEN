import 'package:flutter_test/flutter_test.dart';

import 'package:arken/features/items/data/built_in_templates.dart';
import 'package:arken/features/items/domain/item_search.dart';
import 'package:arken/features/items/domain/item_template.dart';
import 'package:arken/features/items/domain/vault_item.dart';

void main() {
  group('BuiltInTemplates', () {
    test(
      'has the requested templates (plus category extras) with unique ids',
      () {
        expect(BuiltInTemplates.all.map((t) => t.name), [
          'Login',
          'Card',
          'Bank',
          'ID / Passport',
          'Document',
          'Note',
          'Certificate',
          'Vehicle',
          'Medical',
          'Wi-Fi',
        ]);
        final ids = BuiltInTemplates.all.map((t) => t.id).toSet();
        expect(ids, hasLength(BuiltInTemplates.all.length));
      },
    );

    test('field keys are unique within each template', () {
      for (final t in BuiltInTemplates.all) {
        final keys = t.fields.map((f) => f.key).toList();
        expect(keys.toSet(), hasLength(keys.length), reason: t.id);
      }
    });

    test('secrets are marked sensitive', () {
      expect(BuiltInTemplates.login.field('password')!.sensitive, isTrue);
      expect(BuiltInTemplates.card.field('cardNumber')!.sensitive, isTrue);
      expect(BuiltInTemplates.card.field('cvv')!.sensitive, isTrue);
      expect(BuiltInTemplates.card.field('pin')!.sensitive, isTrue);
      expect(BuiltInTemplates.bank.field('accountNumber')!.sensitive, isTrue);
      expect(
        BuiltInTemplates.identity.field('documentNumber')!.sensitive,
        isTrue,
      );
    });

    test('fields survive JSON round-trip', () {
      for (final t in BuiltInTemplates.all) {
        for (final f in t.fields) {
          final back = TemplateField.fromJson(f.toJson());
          expect(back.key, f.key);
          expect(back.label, f.label);
          expect(back.type, f.type);
          expect(back.required, f.required);
          expect(back.sensitive, f.sensitive);
        }
      }
    });

    test('missingRequired reports blank required fields', () {
      final card = BuiltInTemplates.card;
      expect(card.missingRequired({}), ['cardNumber']);
      expect(card.missingRequired({'cardNumber': '   '}), ['cardNumber']);
      expect(card.missingRequired({'cardNumber': '4111'}), isEmpty);
    });

    test('unknown field types fall back to text', () {
      expect(FieldType.parse('hologram'), FieldType.text);
    });
  });

  group('ItemContent JSON', () {
    test('round-trips', () {
      const c = ItemContent(
        title: 'Bank',
        fields: {'a': '1'},
        notes: 'n',
        favorite: true,
        tags: ['x'],
      );
      final back = ItemContent.fromJson(c.toJson());
      expect(back.title, 'Bank');
      expect(back.fields, {'a': '1'});
      expect(back.notes, 'n');
      expect(back.favorite, isTrue);
      expect(back.tags, ['x']);
    });

    test('rejects unknown payload versions', () {
      expect(
        () => ItemContent.fromJson({'v': 99, 'title': 'x'}),
        throwsFormatException,
      );
    });
  });

  group('searchItems', () {
    final templates = {for (final t in BuiltInTemplates.all) t.id: t};
    var t = 0;
    VaultItem item(
      String id,
      String templateId,
      String title, {
      Map<String, String> fields = const {},
      String notes = '',
      List<String> tags = const [],
      bool favorite = false,
      bool deleted = false,
    }) {
      final when = DateTime.utc(2026, 1, 1).add(Duration(minutes: t++));
      return VaultItem(
        id: id,
        templateId: templateId,
        content: ItemContent(
          title: title,
          fields: fields,
          notes: notes,
          tags: tags,
          favorite: favorite,
        ),
        revision: 1,
        createdAt: when,
        updatedAt: when,
        deletedAt: deleted ? when : null,
      );
    }

    final items = [
      item(
        'gmail',
        'login',
        'Gmail',
        fields: {'username': 'nimal@gmail.com', 'password': 'hunter2-secret'},
      ),
      item(
        'visa',
        'card',
        'Visa Platinum',
        fields: {'cardNumber': '4111111111111111', 'issuer': 'Commercial Bank'},
      ),
      item(
        'boc',
        'bank',
        'Savings account',
        fields: {'bankName': 'Bank of Ceylon', 'accountNumber': '9876543210'},
        tags: ['family'],
      ),
      item(
        'passport',
        'identity',
        'My passport',
        fields: {'documentNumber': 'N1234567', 'nationality': 'Sri Lankan'},
      ),
      item('wifi', 'note', 'Home Wi-Fi', notes: 'router in the hall'),
      item('old', 'login', 'Old Gmail', deleted: true),
    ];

    List<String> ids(String q, {String? templateId}) => [
      for (final i in searchItems(
        items,
        q,
        templates: templates,
        templateId: templateId,
      ))
        i.id,
    ];

    test('empty query returns all live items, newest first', () {
      expect(ids(''), ['wifi', 'passport', 'boc', 'visa', 'gmail']);
    });

    test('never returns trashed items', () {
      expect(ids('gmail'), ['gmail']);
    });

    test('matches title case-insensitively', () {
      expect(ids('VISA'), ['visa']);
    });

    test('matches non-sensitive fields, notes, tags and template name', () {
      expect(ids('nimal@gmail'), ['gmail']);
      expect(ids('ceylon'), ['boc']);
      expect(ids('hall'), ['wifi']);
      expect(ids('family'), ['boc']);
      expect(ids('passport'), ['passport']);
      expect(ids('ID /'), ['passport']);
    });

    test('never matches sensitive fields', () {
      expect(ids('hunter2'), isEmpty);
      expect(ids('4111'), isEmpty);
      expect(ids('9876543210'), isEmpty);
      expect(ids('N1234567'), isEmpty);
    });

    test('all terms must match', () {
      expect(ids('bank savings'), ['boc']);
      expect(ids('bank zebra'), isEmpty);
    });

    test('title matches rank above other matches', () {
      // "bank": Savings (bank template + field), Visa (issuer "... Bank").
      final result = ids('bank');
      expect(result.toSet(), {'boc', 'visa'});
      final extra = [...items, item('bank-title', 'note', 'Bank PINs list')];
      final ranked = searchItems(extra, 'bank', templates: templates);
      expect(ranked.first.id, 'bank-title');
    });

    test('favorites first within the same rank', () {
      final extra = [
        item('a', 'note', 'Alpha notes', favorite: true),
        item('b', 'note', 'Alpha newer'),
      ];
      expect(
        searchItems(extra, 'alpha', templates: templates).map((i) => i.id),
        ['a', 'b'],
      );
    });

    test('filters by template', () {
      expect(ids('', templateId: 'login'), ['gmail']);
      expect(ids('bank', templateId: 'card'), ['visa']);
    });
  });
}
