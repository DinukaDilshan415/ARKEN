/// Route paths used across the app. Prefer these over string literals.
abstract final class AppRoutes {
  // Before unlock.
  static const unlock = '/unlock';
  static const recover = '/recover';
  static const createPassword = '/create-password';
  static const recoveryKit = '/recovery-kit';
  static const restore = '/restore'; // requires an unlocked vault

  // Tabs (inside the app shell).
  static const dashboard = '/dashboard';
  static const search = '/search';
  static const security = '/security';
  static const settings = '/settings';

  // Full-screen pages.
  static const setupBiometrics = '/setup-biometrics';
  static const backup = '/backup';
  static const changePassword = '/settings/password';
  static const newRecoveryKit = '/settings/recovery-kit';
  static const categories = '/settings/categories';
  static const newCategory = '/settings/categories/new';
  static String editCategory(String categoryId) =>
      '/settings/categories/edit/$categoryId';
  static const addItemPath = '/items/add';

  static String category(String categoryId) => '/category/$categoryId';

  /// [inCategory]: the list the item was opened from (the wide layout keeps
  /// showing that list next to it).
  static String itemDetail(String itemId, {String? inCategory}) =>
      _withList('/items/$itemId', inCategory);
  static String editItem(String itemId, {String? inCategory}) =>
      _withList('/items/$itemId/edit', inCategory);

  static String _withList(String path, String? category) => category == null
      ? path
      : '$path?in=${Uri.encodeQueryComponent(category)}';
  static String attachment(String itemId, String attachmentId) =>
      '/items/$itemId/attachments/$attachmentId';
  static String itemHistory(String itemId) => '/items/$itemId/history';
  static String itemVersion(String itemId, String versionId) =>
      '/items/$itemId/history/$versionId';
  static String addItem({String? templateId}) => templateId == null
      ? addItemPath
      : '$addItemPath?template=${Uri.encodeQueryComponent(templateId)}';

  /// Setup steps before the vault exists.
  static const onboarding = {createPassword, recoveryKit};

  /// Reachable while a vault exists but is locked. (Restore needs an
  /// unlocked vault: restored items are re-encrypted with its key.)
  static const whileLocked = {unlock, recover};
}
