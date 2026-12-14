import 'component.dart';

enum ListingCondition {
  asNew('kao_novo', 'Kao novo'),
  used('koristeno', 'Korišteno'),
  worn('vidni_tragovi', 'Vidni tragovi upotrebe'),
  faulty('neispravno', 'Neispravno / za dijelove');

  const ListingCondition(this.key, this.label);
  final String key;
  final String label;

  static ListingCondition fromKey(String k) =>
      ListingCondition.values.firstWhere((c) => c.key == k, orElse: () => ListingCondition.used);
}

/// Lokalni oglas za polovnu komponentu.
class Listing {
  const Listing({
    this.id,
    required this.title,
    required this.category,
    this.componentId,
    required this.priceKm,
    required this.condition,
    required this.location,
    required this.contact,
    required this.description,
    required this.createdAt,
  });

  final int? id;
  final String title;
  final ComponentCategory category;

  /// Opciona veza sa komponentom iz kataloga (za poređenje sa cijenom novog dijela).
  final String? componentId;
  final double priceKm;
  final ListingCondition condition;
  final String location;
  final String contact;
  final String description;
  final DateTime createdAt;

  factory Listing.fromDb(Map<String, Object?> r) => Listing(
        id: r['id'] as int,
        title: r['title'] as String,
        category: ComponentCategory.fromKey(r['category'] as String),
        componentId: r['component_id'] as String?,
        priceKm: (r['price'] as num).toDouble(),
        condition: ListingCondition.fromKey(r['condition'] as String),
        location: r['location'] as String,
        contact: r['contact'] as String,
        description: r['description'] as String,
        createdAt: DateTime.fromMillisecondsSinceEpoch(r['created_at'] as int),
      );

  Map<String, Object?> toDb() => {
        if (id != null) 'id': id,
        'title': title,
        'category': category.key,
        'component_id': componentId,
        'price': priceKm,
        'condition': condition.key,
        'location': location,
        'contact': contact,
        'description': description,
        'created_at': createdAt.millisecondsSinceEpoch,
      };
}
