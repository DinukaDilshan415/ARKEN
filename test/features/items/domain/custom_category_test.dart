import 'package:flutter_test/flutter_test.dart';

import 'package:arken/features/items/domain/custom_category.dart';
import 'package:arken/features/items/domain/item_category.dart';
import 'package:arken/features/items/domain/item_template.dart';

const _insurance = ItemTemplate(
  id: 'custom-ab12',
  name: 'Insurance',
  icon: 'insurance',
  fields: [TemplateField(key: 'f1', label: 'Policy number')],
);

const _builtInLogin = ItemTemplate(
  id: 'login',
  name: 'Login',
  icon: 'login',
  isBuiltIn: true,
  fields: [],
);

void main() {
  group('CategoryCatalog', () {
    test('built-ins first, then custom templates as categories', () {
      final catalog = CategoryCatalog(templates: [_builtInLogin, _insurance]);
      expect(catalog.all.length, ItemCategories.all.length + 1);
      final custom = catalog.all.last;
      expect(custom.id, _insurance.id);
      expect(custom.name, 'Insurance');
      expect(custom.isCustom, isTrue);
      expect(custom.templateIds, [_insurance.id]);
      expect(catalog.custom, [custom]);
      expect(catalog.forTemplate(_insurance.id), same(custom));
      expect(catalog.forTemplate('card')!.id, 'finance');
      expect(catalog.byId(_insurance.id), same(custom));
      expect(catalog.byId('all'), ItemCategories.everything);
      expect(catalog.byId('nope'), isNull);
    });

    test('hidden categories leave `visible` but are still found', () {
      final catalog = CategoryCatalog(
        templates: [_insurance],
        hidden: {'medical', _insurance.id},
      );
      final visible = catalog.visible.map((c) => c.id);
      expect(visible, isNot(contains('medical')));
      expect(visible, isNot(contains(_insurance.id)));
      expect(visible, contains('passwords'));
      expect(catalog.isHidden('medical'), isTrue);
      expect(catalog.forTemplate('medical')!.id, 'medical');
      expect(catalog.byId(_insurance.id), isNotNull);
    });

    test('names clash case-insensitively, except with itself', () {
      final catalog = CategoryCatalog(templates: [_insurance]);
      expect(catalog.nameTaken('  insurance '), isTrue);
      expect(catalog.nameTaken('Passwords'), isTrue);
      expect(catalog.nameTaken('all items'), isTrue);
      expect(catalog.nameTaken('Gaming'), isFalse);
      expect(catalog.nameTaken('Insurance', exceptId: _insurance.id), isFalse);
    });

    test('categoryIdForTemplate: built-in category, else the template', () {
      expect(categoryIdForTemplate('bank'), 'finance');
      expect(categoryIdForTemplate('custom-ab12'), 'custom-ab12');
    });
  });

  group('CustomCategoryRules', () {
    test('name rules', () {
      expect(CustomCategoryRules.nameError('  ', taken: false), isNotNull);
      expect(CustomCategoryRules.nameError('x' * 31, taken: false), isNotNull);
      expect(CustomCategoryRules.nameError('Gaming', taken: true), isNotNull);
      expect(CustomCategoryRules.nameError('Gaming', taken: false), isNull);
    });

    test('label rules: required, unique (ignoring case and spaces)', () {
      const labels = ['Policy', 'policy ', 'Phone'];
      expect(CustomCategoryRules.labelError('', labels), isNotNull);
      expect(CustomCategoryRules.labelError('Policy', labels), isNotNull);
      expect(CustomCategoryRules.labelError('Phone', labels), isNull);
    });

    test('nextFieldKey never reuses a key', () {
      expect(CustomCategoryRules.nextFieldKey([]), 'f1');
      expect(
        CustomCategoryRules.nextFieldKey(const [
          TemplateField(key: 'f1', label: 'a'),
          TemplateField(key: 'f7', label: 'b'),
          TemplateField(key: 'username', label: 'c'),
        ]),
        'f8',
      );
    });

    test('field(): passwords and PINs are hidden; only dates expire', () {
      final pw = CustomCategoryRules.field(
        key: 'f1',
        label: ' Password ',
        type: FieldType.password,
      );
      expect(pw.label, 'Password');
      expect(pw.sensitive, isTrue);
      final text = CustomCategoryRules.field(
        key: 'f2',
        label: 'Name',
        type: FieldType.text,
        expiry: true,
      );
      expect(text.sensitive, isFalse);
      expect(text.expiry, isFalse);
      final date = CustomCategoryRules.field(
        key: 'f3',
        label: 'Renewal',
        type: FieldType.date,
        expiry: true,
      );
      expect(date.expiry, isTrue);
    });

    test('build() validates id, name, labels and keys', () {
      ItemTemplate build({
        String id = 'custom-1',
        String name = 'Gaming',
        List<TemplateField> fields = const [],
      }) => CustomCategoryRules.build(
        id: id,
        name: name,
        icon: 'games',
        fields: fields,
      );

      expect(build(name: ' Gaming ').name, 'Gaming');
      expect(build().isBuiltIn, isFalse);
      expect(() => build(id: 'login'), throwsArgumentError);
      expect(() => build(name: ''), throwsArgumentError);
      expect(
        () => build(
          fields: const [
            TemplateField(key: 'f1', label: 'A'),
            TemplateField(key: 'f2', label: 'a'),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => build(
          fields: const [
            TemplateField(key: 'f1', label: 'A'),
            TemplateField(key: 'f1', label: 'B'),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => build(
          fields: [
            for (var i = 0; i <= CustomCategoryRules.maxFields; i++)
              TemplateField(key: 'f$i', label: 'L$i'),
          ],
        ),
        throwsArgumentError,
      );
    });
  });
}
