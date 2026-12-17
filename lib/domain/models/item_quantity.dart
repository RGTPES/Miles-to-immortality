/// Represents an item ID and quantity pair used in recipes, rewards, and breakthroughs.
class ItemQuantity {
  const ItemQuantity({
    required this.itemId,
    required this.quantity,
  });

  factory ItemQuantity.fromJson(Map<String, dynamic> json) {
    return ItemQuantity(
      itemId: json['item_id'] as String,
      quantity: (json['quantity'] as num).toInt(),
    );
  }

  final String itemId;
  final int quantity;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'item_id': itemId,
      'quantity': quantity,
    };
  }
}
