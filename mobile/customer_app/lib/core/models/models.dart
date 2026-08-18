/// Domain models mapped from the ElectroMart REST API (v1).
library models;

double _d(dynamic v) => v == null ? 0 : (v as num).toDouble();
int _i(dynamic v) => v == null ? 0 : (v as num).toInt();
String _s(dynamic v) => v?.toString() ?? '';

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.phone,
    this.avatar,
    this.addresses = const [],
    this.emailVerified = false,
  });

  final String id;
  final String name;
  final String email;
  final String role;
  final String? phone;
  final String? avatar;
  final List<Address> addresses;
  final bool emailVerified;

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: _s(json['_id'] ?? json['id']),
        name: _s(json['name']),
        email: _s(json['email']),
        role: _s(json['role']),
        phone: json['phone'] as String?,
        avatar: json['avatar'] as String?,
        emailVerified: json['emailVerified'] == true,
        addresses: (json['addresses'] as List? ?? [])
            .map((a) => Address.fromJson(a as Map<String, dynamic>))
            .toList(),
      );
}

class Address {
  const Address({
    this.id,
    required this.label,
    required this.fullName,
    required this.phone,
    required this.line1,
    this.line2,
    required this.city,
    this.state,
    this.postalCode,
    this.country = 'Egypt',
    this.isDefault = false,
  });

  final String? id;
  final String label;
  final String fullName;
  final String phone;
  final String line1;
  final String? line2;
  final String city;
  final String? state;
  final String? postalCode;
  final String country;
  final bool isDefault;

  factory Address.fromJson(Map<String, dynamic> json) => Address(
        id: json['_id'] as String?,
        label: _s(json['label']),
        fullName: _s(json['fullName']),
        phone: _s(json['phone']),
        // Backend field names: street / building / apartment.
        line1: _s(json['street'] ?? json['line1']),
        line2: [
          _s(json['building']),
          _s(json['apartment']),
        ].where((s) => s.isNotEmpty).join(', ').isEmpty
            ? json['line2'] as String?
            : [
                _s(json['building']),
                _s(json['apartment']),
              ].where((s) => s.isNotEmpty).join(', '),
        city: _s(json['city']),
        state: json['state'] as String?,
        postalCode: json['postalCode'] as String?,
        country: _s(json['country']).isEmpty ? 'Egypt' : _s(json['country']),
        isDefault: json['isDefault'] == true,
      );

  Map<String, dynamic> toJson() => {
        'label': label,
        'fullName': fullName,
        'phone': phone,
        'street': line1,
        if (line2 != null && line2!.isNotEmpty) 'building': line2,
        'city': city,
        if (state != null && state!.isNotEmpty) 'state': state,
        if (postalCode != null && postalCode!.isNotEmpty) 'postalCode': postalCode,
        'country': country,
        'isDefault': isDefault,
      };

  String get summary =>
      [line1, if (line2?.isNotEmpty == true) line2, city, country].join(', ');
}

class Category {
  const Category({
    required this.id,
    required this.name,
    required this.slug,
    this.image,
    this.icon,
    this.parent,
  });

  final String id;
  final String name;
  final String slug;
  final String? image;
  final String? icon;
  final String? parent;

  factory Category.fromJson(Map<String, dynamic> json) => Category(
        id: _s(json['_id'] ?? json['id']),
        name: _s(json['name']),
        slug: _s(json['slug']),
        image: json['image'] as String?,
        icon: json['icon'] as String?,
        parent: json['parent'] is Map
            ? _s((json['parent'] as Map)['_id'])
            : json['parent'] as String?,
      );
}

class Brand {
  const Brand({required this.id, required this.name, required this.slug, this.logo});

  final String id;
  final String name;
  final String slug;
  final String? logo;

  factory Brand.fromJson(Map<String, dynamic> json) => Brand(
        id: _s(json['_id'] ?? json['id']),
        name: _s(json['name']),
        slug: _s(json['slug']),
        logo: json['logo'] as String?,
      );
}

class ProductVariant {
  const ProductVariant({
    required this.sku,
    this.color,
    this.storage,
    this.ram,
    this.price,
    required this.stock,
  });

  final String sku;
  final String? color;
  final String? storage;
  final String? ram;

  /// Absolute variant price (already discounted server-side); null = product price.
  final double? price;
  final int stock;

  double effectivePrice(double productPrice) => price ?? productPrice;

  factory ProductVariant.fromJson(Map<String, dynamic> json) {
    final base = json['price'] == null ? null : _d(json['price']);
    final discount =
        json['discountPrice'] == null ? null : _d(json['discountPrice']);
    return ProductVariant(
      sku: _s(json['sku']),
      color: json['color'] as String?,
      storage: json['storage'] as String?,
      ram: json['ram'] as String?,
      price: (discount != null && discount > 0 && (base == null || discount < base))
          ? discount
          : base,
      stock: _i(json['stock']),
    );
  }

  String get label => [
        if (color != null && color!.isNotEmpty) color,
        if (storage != null && storage!.isNotEmpty) storage,
        if (ram != null && ram!.isNotEmpty) '$ram RAM',
      ].join(' · ');
}

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.slug,
    required this.sku,
    required this.price,
    this.compareAtPrice,
    required this.stock,
    required this.rating,
    required this.reviewCount,
    this.brand,
    this.category,
    this.description = '',
    this.images = const [],
    this.thumbnail,
    this.specifications = const {},
    this.variants = const [],
    this.warranty,
    this.isFeatured = false,
    this.currency = 'EGP',
  });

  final String id;
  final String name;
  final String slug;
  final String sku;
  final double price;
  final double? compareAtPrice;
  final int stock;
  final double rating;
  final int reviewCount;
  final Brand? brand;
  final Category? category;
  final String description;
  final List<String> images;
  final String? thumbnail;
  final Map<String, dynamic> specifications;
  final List<ProductVariant> variants;
  final String? warranty;
  final bool isFeatured;
  final String currency;

  bool get inStock => stock > 0;
  bool get lowStock => stock > 0 && stock <= 5;
  bool get onSale => compareAtPrice != null && compareAtPrice! > price;
  int get discountPercent =>
      onSale ? (((compareAtPrice! - price) / compareAtPrice!) * 100).round() : 0;
  String get primaryImage =>
      thumbnail ?? (images.isNotEmpty ? images.first : '');

  factory Product.fromJson(Map<String, dynamic> json) {
    // Prices: backend stores price + optional discountPrice (+ compareAtPrice).
    final rawPrice = _d(json['price']);
    final discount =
        json['discountPrice'] == null ? null : _d(json['discountPrice']);
    final effective = (discount != null && discount > 0 && discount < rawPrice)
        ? discount
        : rawPrice;
    final compareAt = json['compareAtPrice'] != null
        ? _d(json['compareAtPrice'])
        : (effective < rawPrice ? rawPrice : null);

    // Images: backend sends [{url, thumbnailUrl, isPrimary, ...}] objects.
    final images = (json['images'] as List? ?? [])
        .map((e) => e is Map ? _s(e['url']) : _s(e))
        .where((u) => u.isNotEmpty)
        .toList();
    String? thumbnail = json['thumbnail'] as String?;
    final firstImage = (json['images'] as List? ?? []).firstOrNull;
    if (thumbnail == null && firstImage is Map) {
      thumbnail = firstImage['thumbnailUrl'] as String?;
    }

    // Specifications: backend sends [{group, key, value}] entries.
    final specs = <String, dynamic>{};
    final rawSpecs = json['specifications'];
    if (rawSpecs is List) {
      for (final s in rawSpecs) {
        if (s is Map && s['key'] != null) specs[_s(s['key'])] = _s(s['value']);
      }
    } else if (rawSpecs is Map) {
      specs.addAll(rawSpecs.cast<String, dynamic>());
    }

    return Product(
      id: _s(json['_id'] ?? json['id']),
      name: _s(json['name']),
      slug: _s(json['slug']),
      sku: _s(json['sku']),
      price: effective,
      compareAtPrice: compareAt,
      stock: _i(json['stock']),
      rating: _d(json['ratingAverage'] ?? json['rating']),
      reviewCount: _i(json['reviewCount']),
      brand: json['brand'] is Map
          ? Brand.fromJson((json['brand'] as Map).cast<String, dynamic>())
          : null,
      category: json['category'] is Map
          ? Category.fromJson((json['category'] as Map).cast<String, dynamic>())
          : null,
      description: _s(json['description']),
      images: images,
      thumbnail: thumbnail,
      specifications: specs,
      variants: (json['variants'] as List? ?? [])
          .map((v) => ProductVariant.fromJson((v as Map).cast<String, dynamic>()))
          .toList(),
      warranty: json['warranty'] as String? ??
          (json['warrantyMonths'] != null
              ? '${_i(json['warrantyMonths'])} months'
              : null),
      isFeatured: json['isFeatured'] == true,
      currency: _s(json['currency']).isEmpty ? 'EGP' : _s(json['currency']),
    );
  }
}

class BannerModel {
  const BannerModel({
    required this.id,
    required this.title,
    this.subtitle,
    required this.image,
    this.targetType,
    this.targetValue,
  });

  final String id;
  final String title;
  final String? subtitle;
  final String image;
  final String? targetType;
  final String? targetValue;

  factory BannerModel.fromJson(Map<String, dynamic> json) => BannerModel(
        id: _s(json['_id'] ?? json['id']),
        title: _s(json['title']),
        subtitle: json['subtitle'] as String?,
        image: _s(json['image']),
        targetType: json['targetType'] as String?,
        targetValue: json['targetValue'] as String?,
      );
}

class CartLine {
  const CartLine({
    required this.product,
    required this.quantity,
    this.variantSku,
    required this.unitPrice,
    required this.lineTotal,
    this.issue,
  });

  final Product product;
  final int quantity;
  final String? variantSku;
  final double unitPrice;
  final double lineTotal;

  /// Server-reported problem: OUT_OF_STOCK | PARTIAL_STOCK | UNAVAILABLE | PRICE_CHANGED
  final String? issue;

  factory CartLine.fromJson(Map<String, dynamic> json) {
    // Backend sends flat lines: {productId, name, slug, sku, image,
    // variantSku, variantLabel, unitPrice, quantity, lineTotal, available}.
    final Map<String, dynamic> productJson = json['product'] is Map
        ? (json['product'] as Map).cast<String, dynamic>()
        : <String, dynamic>{
            '_id': json['productId'],
            'name': json['name'],
            'slug': json['slug'],
            'sku': json['sku'],
            'price': json['unitPrice'],
            'stock': json['available'] ?? 0,
            if (json['image'] != null)
              'images': [
                {'url': json['image']}
              ],
          };
    return CartLine(
      product: Product.fromJson(productJson),
      quantity: _i(json['quantity']),
      variantSku: json['variantSku'] as String?,
      unitPrice: _d(json['unitPrice']),
      lineTotal: _d(json['lineTotal']),
      issue: json['issue'] as String?,
    );
  }

  CartLine withIssue(String? code) => CartLine(
        product: product,
        quantity: quantity,
        variantSku: variantSku,
        unitPrice: unitPrice,
        lineTotal: lineTotal,
        issue: code,
      );
}

class CartTotals {
  const CartTotals({
    required this.subtotal,
    required this.discount,
    required this.shipping,
    required this.tax,
    required this.total,
    this.couponCode,
  });

  final double subtotal;
  final double discount;
  final double shipping;
  final double tax;
  final double total;
  final String? couponCode;

  factory CartTotals.fromJson(Map<String, dynamic> json) => CartTotals(
        subtotal: _d(json['subtotal']),
        discount: _d(json['discount']),
        shipping: _d(json['shippingFee'] ?? json['shipping']),
        tax: _d(json['tax']),
        total: _d(json['total']),
        couponCode: json['couponCode'] as String?,
      );

  static const empty =
      CartTotals(subtotal: 0, discount: 0, shipping: 0, tax: 0, total: 0);
}

class Cart {
  const Cart({required this.items, required this.totals, this.warnings = const []});

  final List<CartLine> items;
  final CartTotals totals;
  final List<String> warnings;

  int get itemCount => items.fold(0, (sum, l) => sum + l.quantity);
  bool get isEmpty => items.isEmpty;

  factory Cart.fromJson(Map<String, dynamic> json) {
    var items = ((json['lines'] ?? json['items']) as List? ?? [])
        .map((i) => CartLine.fromJson((i as Map).cast<String, dynamic>()))
        .toList();

    // Backend reports problems separately: issues = [{productId, code, message}].
    final warnings = <String>[];
    final issueByProduct = <String, String>{};
    for (final raw in (json['issues'] as List? ?? [])) {
      if (raw is! Map) continue;
      final code = _s(raw['code']);
      final message = _s(raw['message']);
      if (message.isNotEmpty) warnings.add(message);
      final pid = _s(raw['productId']);
      if (pid.isNotEmpty) issueByProduct[pid] = code;
    }
    if (json['couponIssue'] is Map) {
      final msg = _s((json['couponIssue'] as Map)['message']);
      if (msg.isNotEmpty) warnings.add(msg);
    }
    if (issueByProduct.isNotEmpty) {
      items = items
          .map((l) => issueByProduct.containsKey(l.product.id)
              ? l.withIssue(issueByProduct[l.product.id])
              : l)
          .toList();
    }

    var totals = json['totals'] is Map
        ? CartTotals.fromJson((json['totals'] as Map).cast<String, dynamic>())
        : CartTotals.empty;
    // Coupon code lives at the cart root in the backend view.
    if (totals.couponCode == null && json['couponCode'] != null) {
      totals = CartTotals(
        subtotal: totals.subtotal,
        discount: totals.discount,
        shipping: totals.shipping,
        tax: totals.tax,
        total: totals.total,
        couponCode: _s(json['couponCode']),
      );
    }
    return Cart(items: items, totals: totals, warnings: warnings);
  }

  static const empty = Cart(items: [], totals: CartTotals.empty);
}

class OrderItem {
  const OrderItem({
    required this.name,
    required this.image,
    required this.quantity,
    required this.unitPrice,
    required this.lineTotal,
    this.productId,
    this.variantSku,
  });

  final String name;
  final String image;
  final int quantity;
  final double unitPrice;
  final double lineTotal;
  final String? productId;
  final String? variantSku;

  factory OrderItem.fromJson(Map<String, dynamic> json) => OrderItem(
        name: _s(json['name']),
        image: _s(json['image']),
        quantity: _i(json['quantity']),
        unitPrice: _d(json['unitPrice']),
        lineTotal: _d(json['lineTotal']),
        productId: json['product'] is Map
            ? _s((json['product'] as Map)['_id'])
            : json['product'] as String?,
        variantSku: json['variantSku'] as String?,
      );
}

class StatusEvent {
  const StatusEvent({required this.status, required this.at, this.note});

  final String status;
  final DateTime at;
  final String? note;

  factory StatusEvent.fromJson(Map<String, dynamic> json) => StatusEvent(
        status: _s(json['status']),
        at: DateTime.tryParse(_s(json['at'] ?? json['timestamp'])) ?? DateTime.now(),
        note: json['note'] as String?,
      );
}

class Order {
  const Order({
    required this.id,
    required this.orderNumber,
    required this.status,
    required this.paymentStatus,
    required this.paymentMethod,
    required this.items,
    required this.totals,
    required this.createdAt,
    this.shippingAddress,
    this.trackingNumber,
    this.statusHistory = const [],
    this.shippingMethod,
  });

  final String id;
  final String orderNumber;
  final String status;
  final String paymentStatus;
  final String paymentMethod;
  final List<OrderItem> items;
  final CartTotals totals;
  final DateTime createdAt;
  final Address? shippingAddress;
  final String? trackingNumber;
  final List<StatusEvent> statusHistory;
  final String? shippingMethod;

  bool get canCancel =>
      const {'pending', 'confirmed', 'processing'}.contains(status);
  bool get canRetryPayment =>
      paymentMethod == 'paymob' &&
      const {'pending', 'failed'}.contains(paymentStatus) &&
      status != 'cancelled';

  factory Order.fromJson(Map<String, dynamic> json) => Order(
        id: _s(json['_id'] ?? json['id']),
        orderNumber: _s(json['orderNumber']),
        status: _s(json['status']),
        paymentStatus: _s(json['paymentStatus']),
        paymentMethod: _s(json['paymentMethod']),
        items: (json['items'] as List? ?? [])
            .map((i) => OrderItem.fromJson((i as Map).cast<String, dynamic>()))
            .toList(),
        totals: CartTotals(
          subtotal: _d(json['subtotal']),
          discount: _d(json['discount']),
          shipping: _d(json['shippingFee']),
          tax: _d(json['tax']),
          total: _d(json['total']),
          couponCode: json['couponCode'] as String?,
        ),
        createdAt: DateTime.tryParse(_s(json['createdAt'])) ?? DateTime.now(),
        shippingAddress: json['shippingAddress'] is Map
            ? Address.fromJson(
                (json['shippingAddress'] as Map).cast<String, dynamic>(),
              )
            : null,
        trackingNumber: json['trackingNumber'] as String?,
        shippingMethod: json['shippingMethod'] as String?,
        statusHistory: (json['statusHistory'] as List? ?? [])
            .map((e) => StatusEvent.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
      );
}

class Review {
  const Review({
    required this.id,
    required this.rating,
    required this.title,
    required this.comment,
    required this.userName,
    required this.createdAt,
    this.verifiedPurchase = false,
    this.images = const [],
  });

  final String id;
  final int rating;
  final String title;
  final String comment;
  final String userName;
  final DateTime createdAt;
  final bool verifiedPurchase;
  final List<String> images;

  factory Review.fromJson(Map<String, dynamic> json) => Review(
        id: _s(json['_id'] ?? json['id']),
        rating: _i(json['rating']),
        title: _s(json['title']),
        comment: _s(json['comment']),
        userName: json['user'] is Map ? _s((json['user'] as Map)['name']) : 'Customer',
        createdAt: DateTime.tryParse(_s(json['createdAt'])) ?? DateTime.now(),
        verifiedPurchase: json['isVerifiedPurchase'] == true ||
            json['verifiedPurchase'] == true,
        images: (json['images'] as List? ?? []).map(_s).toList(),
      );
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    required this.read,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String message;
  final String type;
  final bool read;
  final DateTime createdAt;

  factory AppNotification.fromJson(Map<String, dynamic> json) => AppNotification(
        id: _s(json['_id'] ?? json['id']),
        title: _s(json['title']),
        message: _s(json['message']),
        type: _s(json['type']),
        read: json['isRead'] == true || json['read'] == true,
        createdAt: DateTime.tryParse(_s(json['createdAt'])) ?? DateTime.now(),
      );
}

class Paged<T> {
  const Paged({required this.items, required this.page, required this.totalPages, required this.total});

  final List<T> items;
  final int page;
  final int totalPages;
  final int total;

  bool get hasMore => page < totalPages;

  factory Paged.fromEnvelope(
    Map<String, dynamic> envelope,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    var meta = (envelope['meta'] as Map?)?.cast<String, dynamic>() ?? {};
    // Backend paginated envelope: {data: {items: [...]}, meta: {pagination: {...}}}
    if (meta['pagination'] is Map) {
      meta = (meta['pagination'] as Map).cast<String, dynamic>();
    }
    final data = envelope['data'];
    final list = data is Map
        ? (data['items'] as List? ?? [])
        : (data as List? ?? []);
    // Some list endpoints (e.g. notifications) inline paging in `data`.
    final inline = data is Map ? data : const {};
    final page = _i(meta['page'] ?? inline['page'] ?? 1);
    final total = _i(meta['total'] ?? inline['total'] ?? list.length);
    final limit = _i(meta['limit'] ?? inline['limit'] ?? 0);
    final totalPages = meta['totalPages'] != null
        ? _i(meta['totalPages'])
        : (limit > 0 ? ((total + limit - 1) ~/ limit) : 1);
    return Paged(
      items: list.map((e) => fromJson((e as Map).cast<String, dynamic>())).toList(),
      page: page,
      totalPages: totalPages < 1 ? 1 : totalPages,
      total: total,
    );
  }
}
