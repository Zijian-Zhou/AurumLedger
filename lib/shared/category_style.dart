import 'package:accounting_app/core/domain/bookkeeping_models.dart';
import 'package:flutter/material.dart';

/// Icon keys persisted in `category.icon`; unknown keys fall back gracefully.
/// Keys are stable: never rename or remove one (stored data refers to it).
abstract final class CategoryIcons {
  /// Icons grouped for the picker, in display order.
  static const Map<String, Map<String, IconData>> groups =
      <String, Map<String, IconData>>{
        'food': <String, IconData>{
          'food': Icons.restaurant_rounded,
          'coffee': Icons.local_cafe_rounded,
          'groceries': Icons.local_grocery_store_rounded,
          'snacks': Icons.icecream_rounded,
          'breakfast': Icons.egg_alt_rounded,
          'lunch': Icons.lunch_dining_rounded,
          'dinner': Icons.dinner_dining_rounded,
          'fastfood': Icons.fastfood_rounded,
          'noodles': Icons.ramen_dining_rounded,
          'bakery': Icons.bakery_dining_rounded,
          'cake': Icons.cake_rounded,
          'takeout': Icons.delivery_dining_rounded,
          'tea': Icons.emoji_food_beverage_rounded,
          'drinks': Icons.local_bar_rounded,
          'wine': Icons.wine_bar_rounded,
          'liquor': Icons.liquor_rounded,
          'produce': Icons.eco_rounded,
          'kitchen_food': Icons.soup_kitchen_rounded,
        },
        'transport': <String, IconData>{
          'transport': Icons.directions_subway_rounded,
          'bus': Icons.directions_bus_rounded,
          'train': Icons.train_rounded,
          'taxi': Icons.local_taxi_rounded,
          'car': Icons.directions_car_rounded,
          'fuel': Icons.local_gas_station_rounded,
          'ev': Icons.ev_station_rounded,
          'parking': Icons.local_parking_rounded,
          'tolls': Icons.toll_rounded,
          'car_repair': Icons.car_repair_rounded,
          'bike': Icons.pedal_bike_rounded,
          'motorcycle': Icons.two_wheeler_rounded,
          'scooter': Icons.electric_scooter_rounded,
          'boat': Icons.directions_boat_rounded,
          'flight_ticket': Icons.airplane_ticket_rounded,
        },
        'shopping': <String, IconData>{
          'shopping': Icons.shopping_bag_rounded,
          'cart': Icons.shopping_cart_rounded,
          'store': Icons.storefront_rounded,
          'online': Icons.local_shipping_rounded,
          'clothes': Icons.checkroom_rounded,
          'makeup': Icons.face_retouching_natural_rounded,
          'jewelry': Icons.diamond_rounded,
          'watch': Icons.watch_rounded,
          'digital': Icons.devices_rounded,
          'electronics': Icons.laptop_rounded,
          'phone_device': Icons.phone_iphone_rounded,
          'headphones': Icons.headphones_rounded,
          'camera': Icons.photo_camera_rounded,
          'furniture': Icons.chair_rounded,
          'appliances': Icons.kitchen_rounded,
          'tv_device': Icons.tv_rounded,
        },
        'home': <String, IconData>{
          'housing': Icons.home_rounded,
          'property': Icons.apartment_rounded,
          'mortgage': Icons.real_estate_agent_rounded,
          'utilities': Icons.bolt_rounded,
          'water': Icons.water_drop_rounded,
          'gas': Icons.local_fire_department_rounded,
          'phone': Icons.smartphone_rounded,
          'internet': Icons.wifi_rounded,
          'repair': Icons.build_rounded,
          'tools': Icons.hardware_rounded,
          'cleaning': Icons.cleaning_services_rounded,
          'laundry': Icons.local_laundry_service_rounded,
          'garden': Icons.yard_rounded,
          'plants': Icons.local_florist_rounded,
          'bed': Icons.bed_rounded,
          'lighting': Icons.lightbulb_rounded,
        },
        'fun': <String, IconData>{
          'entertainment': Icons.movie_rounded,
          'subscription': Icons.subscriptions_rounded,
          'tv': Icons.live_tv_rounded,
          'music': Icons.music_note_rounded,
          'concert': Icons.theater_comedy_rounded,
          'ktv': Icons.mic_rounded,
          'games': Icons.sports_esports_rounded,
          'party': Icons.celebration_rounded,
          'hobby': Icons.palette_rounded,
          'photo': Icons.photo_library_rounded,
          'sports': Icons.fitness_center_rounded,
          'soccer': Icons.sports_soccer_rounded,
          'basketball': Icons.sports_basketball_rounded,
          'tennis': Icons.sports_tennis_rounded,
          'swimming': Icons.pool_rounded,
          'golf': Icons.golf_course_rounded,
          'hiking': Icons.hiking_rounded,
          'lottery': Icons.casino_rounded,
        },
        'travel': <String, IconData>{
          'travel': Icons.flight_rounded,
          'hotel': Icons.hotel_rounded,
          'luggage': Icons.luggage_rounded,
          'beach': Icons.beach_access_rounded,
          'attraction': Icons.attractions_rounded,
          'ticket': Icons.confirmation_number_rounded,
          'map': Icons.map_rounded,
          'cabin': Icons.cabin_rounded,
          'camping': Icons.festival_rounded,
          'visa': Icons.badge_rounded,
          'cruise': Icons.sailing_rounded,
        },
        'health': <String, IconData>{
          'health': Icons.medical_services_rounded,
          'hospital': Icons.local_hospital_rounded,
          'pharmacy': Icons.local_pharmacy_rounded,
          'medicine': Icons.medication_rounded,
          'vaccine': Icons.vaccines_rounded,
          'dental': Icons.sentiment_satisfied_rounded,
          'eyes': Icons.visibility_rounded,
          'therapy': Icons.psychology_rounded,
          'yoga': Icons.self_improvement_rounded,
          'beauty': Icons.spa_rounded,
          'haircut': Icons.content_cut_rounded,
          'insurance': Icons.health_and_safety_rounded,
        },
        'family': <String, IconData>{
          'kids': Icons.child_friendly_rounded,
          'baby': Icons.baby_changing_station_rounded,
          'toys': Icons.toys_rounded,
          'family': Icons.family_restroom_rounded,
          'elderly': Icons.elderly_rounded,
          'pets': Icons.pets_rounded,
          'love': Icons.favorite_rounded,
          'gifts': Icons.card_giftcard_rounded,
          'social': Icons.people_rounded,
          'charity': Icons.volunteer_activism_rounded,
          'wedding': Icons.diversity_1_rounded,
          'flowers': Icons.local_florist_outlined,
        },
        'learning': <String, IconData>{
          'education': Icons.school_rounded,
          'books': Icons.menu_book_rounded,
          'course': Icons.cast_for_education_rounded,
          'stationery': Icons.edit_rounded,
          'office': Icons.business_center_rounded,
          'printing': Icons.print_rounded,
          'software': Icons.code_rounded,
          'cloud': Icons.cloud_rounded,
          'language': Icons.translate_rounded,
          'exam': Icons.assignment_rounded,
        },
        'finance': <String, IconData>{
          'salary': Icons.work_rounded,
          'bonus': Icons.emoji_events_rounded,
          'sidejob': Icons.handyman_rounded,
          'freelance': Icons.design_services_rounded,
          'investment': Icons.trending_up_rounded,
          'stocks': Icons.show_chart_rounded,
          'dividend': Icons.pie_chart_rounded,
          'interest': Icons.savings_rounded,
          'crypto': Icons.currency_bitcoin_rounded,
          'exchange': Icons.currency_exchange_rounded,
          'redpacket': Icons.redeem_rounded,
          'cashback': Icons.price_change_rounded,
          'refund': Icons.undo_rounded,
          'reimburse': Icons.receipt_long_rounded,
          'rent_in': Icons.key_rounded,
          'wallet': Icons.account_balance_wallet_rounded,
          'loan': Icons.credit_card_rounded,
          'repayment': Icons.payments_rounded,
          'transfer': Icons.swap_horiz_rounded,
          'tax': Icons.account_balance_rounded,
          'fee': Icons.receipt_rounded,
        },
        'other': <String, IconData>{
          'other': Icons.more_horiz_rounded,
          'star': Icons.star_rounded,
          'label': Icons.label_rounded,
          'flag': Icons.flag_rounded,
          'event': Icons.event_rounded,
          'mail': Icons.mail_rounded,
          'smoking': Icons.smoking_rooms_rounded,
          'security': Icons.lock_rounded,
          'help': Icons.help_rounded,
        },
      };

  /// Every icon by key.
  static final Map<String, IconData> all = <String, IconData>{
    for (final group in groups.values) ...group,
  };

  static IconData of(String? key) => all[key] ?? Icons.label_rounded;
}

/// Category hues chosen to stay distinguishable on charcoal and on white.
abstract final class CategoryPalette {
  static const List<int> colors = <int>[
    0xFFE8836B, // coral
    0xFFE6A85C, // amber
    0xFFD9C35A, // mustard
    0xFF8CC46B, // leaf
    0xFF4DBA9A, // teal
    0xFF54A8D9, // sky
    0xFF6F86E0, // indigo
    0xFF9B7BE0, // violet
    0xFFD47BC4, // orchid
    0xFFE07890, // rose
    0xFFA89A86, // stone
    0xFF7FA3A0, // sage
  ];

  static Color of(int? value, {int fallbackIndex = 0}) =>
      Color(value ?? colors[fallbackIndex % colors.length]);
}

class CategoryPreset {
  const CategoryPreset(this.icon, this.en, this.zh, this.kind, this.color);

  final String icon;
  final String en;
  final String zh;
  final EventKind kind;
  final int color;

  String name({required bool chinese}) => chinese ? zh : en;

  static const List<CategoryPreset> defaults = <CategoryPreset>[
    CategoryPreset('food', 'Dining', '餐饮', EventKind.expense, 0xFFE8836B),
    CategoryPreset(
      'groceries',
      'Groceries',
      '买菜',
      EventKind.expense,
      0xFF8CC46B,
    ),
    CategoryPreset(
      'transport',
      'Transport',
      '交通',
      EventKind.expense,
      0xFF54A8D9,
    ),
    CategoryPreset('shopping', 'Shopping', '购物', EventKind.expense, 0xFFD47BC4),
    CategoryPreset('housing', 'Housing', '住房', EventKind.expense, 0xFFE6A85C),
    CategoryPreset('utilities', 'Bills', '水电缴费', EventKind.expense, 0xFFD9C35A),
    CategoryPreset('phone', 'Phone & net', '通讯', EventKind.expense, 0xFF6F86E0),
    CategoryPreset('entertainment', 'Fun', '娱乐', EventKind.expense, 0xFF9B7BE0),
    CategoryPreset('health', 'Health', '医疗', EventKind.expense, 0xFF4DBA9A),
    CategoryPreset(
      'education',
      'Learning',
      '学习',
      EventKind.expense,
      0xFF7FA3A0,
    ),
    CategoryPreset('travel', 'Travel', '旅行', EventKind.expense, 0xFF54A8D9),
    CategoryPreset('social', 'Social', '人情', EventKind.expense, 0xFFE07890),
    CategoryPreset(
      'subscription',
      'Subscriptions',
      '订阅',
      EventKind.expense,
      0xFF6F86E0,
    ),
    CategoryPreset('other', 'Other', '其他', EventKind.expense, 0xFFA89A86),
    CategoryPreset('salary', 'Salary', '工资', EventKind.income, 0xFF4DBA9A),
    CategoryPreset('bonus', 'Bonus', '奖金', EventKind.income, 0xFFE6A85C),
    CategoryPreset(
      'investment',
      'Investment',
      '理财',
      EventKind.income,
      0xFF6F86E0,
    ),
    CategoryPreset('sidejob', 'Side job', '兼职', EventKind.income, 0xFF8CC46B),
    CategoryPreset('redpacket', 'Gifts', '红包礼金', EventKind.income, 0xFFE8836B),
    CategoryPreset('other', 'Other', '其他', EventKind.income, 0xFFA89A86),
  ];
}

/// Account-type icon used across Assets and pickers.
IconData accountIcon(AccountType type) => switch (type) {
  AccountType.cash => Icons.payments_rounded,
  AccountType.bank => Icons.account_balance_rounded,
  AccountType.debit => Icons.credit_card_rounded,
  AccountType.credit => Icons.credit_score_rounded,
  AccountType.eWallet => Icons.account_balance_wallet_rounded,
  AccountType.storedValue => Icons.card_membership_rounded,
  AccountType.debt => Icons.request_quote_rounded,
};
