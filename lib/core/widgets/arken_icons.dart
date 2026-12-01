import 'package:material_ui/material_ui.dart';

import 'package:arken/features/items/domain/item_category.dart';

/// Icon of a new custom category until the user picks one.
const customCategoryIconDefault = 'folder';

/// Icons a user can give a custom category, by stored name. Names are
/// stable (saved in the vault and in backups).
const customCategoryIcons = <String, IconData>{
  'folder': Icons.folder_rounded,
  'home': Icons.home_rounded,
  'work': Icons.work_rounded,
  'shopping': Icons.shopping_bag_rounded,
  'travel': Icons.flight_rounded,
  'hotel': Icons.hotel_rounded,
  'pets': Icons.pets_rounded,
  'fitness': Icons.fitness_center_rounded,
  'games': Icons.sports_esports_rounded,
  'music': Icons.music_note_rounded,
  'movies': Icons.movie_rounded,
  'photo': Icons.photo_camera_rounded,
  'phone': Icons.smartphone_rounded,
  'computer': Icons.computer_rounded,
  'cloud': Icons.cloud_rounded,
  'email': Icons.email_rounded,
  'chat': Icons.chat_rounded,
  'gift': Icons.card_giftcard_rounded,
  'receipt': Icons.receipt_long_rounded,
  'savings': Icons.savings_rounded,
  'insurance': Icons.verified_user_rounded,
  'family': Icons.family_restroom_rounded,
  'child': Icons.child_care_rounded,
  'star': Icons.star_rounded,
  'heart': Icons.favorite_rounded,
  'key_card': Icons.vpn_key_rounded,
  'server': Icons.dns_rounded,
  'crypto': Icons.currency_bitcoin_rounded,
};

/// Icon of any category: bold tile icons for built-ins, the chosen one
/// for custom categories.
IconData categoryIcon(ItemCategory category) => category.isCustom
    ? customCategoryIcons[category.icon] ?? Icons.folder_rounded
    : categoryTileIcon(category.id);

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
  _ => customCategoryIcons[name] ?? Icons.folder_outlined,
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
