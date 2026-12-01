import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:arken/features/backup/data/backup_service.dart';
import 'package:arken/features/backup/domain/backup_models.dart';
import 'package:arken/features/items/data/item_providers.dart';
import 'package:arken/features/items/domain/custom_category.dart';
import 'package:arken/features/items/domain/item_repository.dart';
import 'package:arken/features/items/domain/item_template.dart';
import 'package:arken/features/items/domain/vault_item.dart';
import 'package:arken/features/items/presentation/controllers/categories_controller.dart';
import 'package:arken/features/items/presentation/controllers/items_controller.dart';
import 'package:arken/features/settings/data/settings_repository.dart';

import '../../../helpers/test_env.dart';

const _backupPw = 'Separate backup pass 42!';

void main() {
  late TestEnv env;
  late ProviderContainer c;

  setUp(() async {
    env = await TestEnv.create();
    c = await env.unlockedWith([]);
    await c.read(templatesProvider.future);
  });
  tearDown(() => env.dispose());

  CategoriesController categories() => c.read(categoriesControllerProvider);

  Future<ItemTemplate> createInsurance() => categories().create(
    name: 'Insurance',
    icon: 'insurance',
    fields: [
      CustomCategoryRules.field(
        key: 'f1',
        label: 'Policy number',
        type: FieldType.text,
      ),
      CustomCategoryRules.field(
        key: 'f2',
        label: 'Portal password',
        type: FieldType.password,
      ),
      CustomCategoryRules.field(
        key: 'f3',
        label: 'Renewal',
        type: FieldType.date,
        expiry: true,
      ),
    ],
  );

  test('a new category is a custom template with its own fields', () async {
    final t = await createInsurance();
    expect(t.id, startsWith(CustomCategoryRules.idPrefix));
    expect(t.isBuiltIn, isFalse);
    expect(t.fields.map((f) => f.label), [
      'Policy number',
      'Portal password',
      'Renewal',
    ]);
    expect(t.fields[1].sensitive, isTrue);

    final catalog = c.read(categoryCatalogProvider);
    final category = catalog.byId(t.id)!;
    expect(category.isCustom, isTrue);
    expect(catalog.visible.last.id, t.id);
    // Sorted after every built-in template.
    final all = await c.read(templateRepositoryProvider).getAll();
    expect(all.last.id, t.id);

    // Items can use it and are counted on the dashboard.
    await c
        .read(itemsControllerProvider.notifier)
        .create(
          t.id,
          const ItemContent(title: 'Car policy', fields: {'f1': 'P-001'}),
        );
    final overview = await c.read(vaultOverviewProvider.future);
    expect(overview.categoryCounts[t.id], 1);
  });

  test('names must be unique among all categories', () async {
    await createInsurance();
    await expectLater(
      categories().create(name: 'insurance', icon: 'home', fields: const []),
      throwsArgumentError,
    );
    await expectLater(
      categories().create(name: 'Medical', icon: 'home', fields: const []),
      throwsArgumentError,
    );
  });

  test('editing renames and adds fields; item values stay', () async {
    final t = await createInsurance();
    await c
        .read(itemsControllerProvider.notifier)
        .create(
          t.id,
          const ItemContent(title: 'Car policy', fields: {'f1': 'P-001'}),
        );
    final updated = await categories().update(
      ItemTemplate(
        id: t.id,
        name: 'Insurance policies',
        icon: 'shield',
        fields: [
          CustomCategoryRules.field(
            key: 'f1',
            label: 'Policy no.',
            type: FieldType.text,
          ),
          ...t.fields.skip(1),
          CustomCategoryRules.field(
            key: 'f4',
            label: 'Agent phone',
            type: FieldType.phone,
          ),
        ],
      ),
    );
    expect(updated.name, 'Insurance policies');
    expect(updated.fields.first.label, 'Policy no.');
    expect(updated.fields.last.key, 'f4');
    expect(c.read(categoryCatalogProvider).byId(t.id)!.name, updated.name);
    final item = (await c.read(itemRepositoryProvider).getAll()).single;
    expect(item.content.fields['f1'], 'P-001');

    // Saved fields can't be dropped.
    await expectLater(
      categories().update(
        ItemTemplate(
          id: t.id,
          name: 'Insurance',
          icon: 'shield',
          fields: [t.fields.first],
        ),
      ),
      throwsArgumentError,
    );
    // Built-ins can't be edited.
    await expectLater(
      categories().update(
        const ItemTemplate(id: 'login', name: 'Mine', icon: 'x', fields: []),
      ),
      throwsStateError,
    );
  });

  test('delete only when no item (even trashed) uses it', () async {
    final t = await createInsurance();
    final items = c.read(itemsControllerProvider.notifier);
    final item = await items.create(t.id, const ItemContent(title: 'Policy'));
    await items.moveToTrash(item.id);
    expect(await categories().itemCount(t.id), 1);
    await expectLater(
      categories().delete(t.id),
      throwsA(isA<TemplateInUseException>()),
    );

    await c.read(itemRepositoryProvider).purge(item.id);
    await categories().setHidden(t.id, hidden: true);
    await categories().delete(t.id);
    expect(c.read(categoryCatalogProvider).byId(t.id), isNull);
    expect(await c.read(templateRepositoryProvider).getById(t.id), isNull);
    // Its hidden flag goes with it.
    expect(c.read(categoryCatalogProvider).hidden, isEmpty);
  });

  test('built-in templates can never be deleted', () async {
    await c.read(templateRepositoryProvider).delete('login');
    expect(
      await c.read(templateRepositoryProvider).getById('login'),
      isNotNull,
    );
  });

  test('hidden categories are saved and survive a restart', () async {
    await categories().setHidden('medical', hidden: true);
    await categories().setHidden('vehicles', hidden: true);
    await categories().setHidden('vehicles', hidden: false);
    expect(c.read(categoryCatalogProvider).hidden, {'medical'});
    final stored = await SettingsRepository(env.db).load();
    expect(stored.hiddenCategories, {'medical'});
  });

  test('custom categories and their items are in backups', () async {
    final t = await createInsurance();
    await c
        .read(itemsControllerProvider.notifier)
        .create(
          t.id,
          const ItemContent(title: 'Home policy', fields: {'f1': 'H-77'}),
        );
    final out = Directory('${env.directory.path}/exports');
    final result = await c
        .read(backupServiceProvider)
        .export(
          kind: BackupPasswordKind.separate,
          password: _backupPw,
          destination: FolderDestination(out),
        );
    final file = File('${out.path}/${result!.fileName}');

    final target = await TestEnv.create();
    addTearDown(target.dispose);
    final dst = await target.unlockedWith([]);
    final service = dst.read(backupServiceProvider);
    final verified = await service.verify(file, _backupPw);
    try {
      expect(verified.preview.categoryCount, 1);
      await service.restore(verified, RestoreMode.replace);
    } finally {
      verified.dispose();
    }

    final restored = await dst.read(templateRepositoryProvider).getById(t.id);
    expect(restored!.name, 'Insurance');
    expect(restored.fields.map((f) => f.key), ['f1', 'f2', 'f3']);
    final item = (await dst.read(itemRepositoryProvider).getAll()).single;
    expect(item.templateId, t.id);
    expect(item.content.fields['f1'], 'H-77');
  });
}
