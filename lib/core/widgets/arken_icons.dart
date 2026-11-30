import 'package:material_ui/material_ui.dart';

/// Maps template/category icon names (stored as strings) to icons.
IconData arkenIcon(String name) => switch (name) {
  'lock' => Icons.lock_outline_rounded,
  'login' => Icons.lock_outline_rounded,
  'credit_card' => Icons.credit_card_rounded,
  'account_balance' => Icons.account_balance_outlined,
  'badge' => Icons.badge_outlined,
  'description' => Icons.description_outlined,
  'school' => Icons.school_outlined,
  'directions_car' => Icons.directions_car_outlined,
  'medical' => Icons.health_and_safety_outlined,
  'sticky_note' => Icons.sticky_note_2_outlined,
  'key' => Icons.key_rounded,
  'wifi' => Icons.wifi_rounded,
  'apps' => Icons.grid_view_rounded,
  _ => Icons.folder_outlined,
};

/// Bolder, filled icons for the dashboard category tiles, by category id.
IconData categoryTileIcon(String categoryId) => switch (categoryId) {
  'passwords' => Icons.password_rounded,
  'finance' => Icons.account_balance_wallet_rounded,
  'identity' => Icons.badge_rounded,
  'documents' => Icons.folder_copy_rounded,
  'education' => Icons.school_rounded,
  'vehicles' => Icons.directions_car_filled_rounded,
  'medical' => Icons.medical_services_rounded,
  'notes' => Icons.sticky_note_2_rounded,
  'keys' => Icons.wifi_password_rounded,
  'all' => Icons.grid_view_rounded,
  _ => Icons.folder_rounded,
};
