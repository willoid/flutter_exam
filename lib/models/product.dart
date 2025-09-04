enum PriceChange { none, up, down }

class Product {
  final int id;
  final String title;
  final double originalPrice; // There will be a change in price
  final String description;
  final String category;
  final String image;
  final double rating;

  double currentPrice; // fluctuating price
  PriceChange priceChangeStatus; // price change status

  Product({
    required this.id,
    required this.title,
    required this.originalPrice,
    required this.description,
    required this.category,
    required this.image,
    required this.rating,
  })  : currentPrice = originalPrice, // Initialize currentPrice
        priceChangeStatus = PriceChange.none; // Initialize status

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: json['id'] as int,
      title: json['title'] as String,
      originalPrice: (json['price'] as num).toDouble(),
      description: json['description'] as String,
      category: json['category'] as String,
      image: json['image'] as String,
      rating: (json['rating']['rate'] as num).toDouble(),
    );
  }
}
