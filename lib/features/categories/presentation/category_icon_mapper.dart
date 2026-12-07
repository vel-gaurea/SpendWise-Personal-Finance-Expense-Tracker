import 'package:material_ui/material_ui.dart';

/// Maps persisted category `iconKey` tokens to Material icons.
IconData iconForCategoryKey(String key) {
  return switch (key) {
    'restaurant' => Icons.restaurant_outlined,
    'shopping_cart' => Icons.shopping_cart_outlined,
    'directions_car' => Icons.directions_car_outlined,
    'receipt_long' => Icons.receipt_long_outlined,
    'home' => Icons.home_outlined,
    'medical_services' => Icons.medical_services_outlined,
    'shopping_bag' => Icons.shopping_bag_outlined,
    'movie' => Icons.movie_outlined,
    'school' => Icons.school_outlined,
    'work' => Icons.work_outline,
    'laptop_mac' => Icons.laptop_mac_outlined,
    'storefront' => Icons.storefront_outlined,
    'trending_up' => Icons.trending_up_outlined,
    'card_giftcard' => Icons.card_giftcard_outlined,
    'payments' => Icons.payments_outlined,
    'local_cafe' => Icons.local_cafe_outlined,
    _ => Icons.category_outlined,
  };
}
