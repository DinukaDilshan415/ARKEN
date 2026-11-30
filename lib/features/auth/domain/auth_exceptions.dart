/// The master password typed to confirm an action (backup, password
/// change, new Recovery Kit) does not unlock this vault.
class WrongMasterPasswordException implements Exception {
  const WrongMasterPasswordException();
}
