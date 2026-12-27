import '../../../core/config/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/json_read.dart';

/// Ilova ochilganda chiqadigan karta qanchalik tez-tez ko'rsatilishi.
enum LaunchStoryFrequency {
  everyOpen('every_open'),
  daily('daily'),
  weekly('weekly'),
  once('once');

  const LaunchStoryFrequency(this.wire);
  final String wire;

  static LaunchStoryFrequency fromWire(String? value) => values.firstWhere(
    (item) => item.wire == value,
    orElse: () => LaunchStoryFrequency.daily,
  );
}

/// To'liq ekranli reklama kartasi (`GET /launch-stories/`). Sarlavha va narx
/// rasmning o'zida; ilova faqat rasm, chiziqlar, X va tugmani chizadi.
class LaunchStory {
  const LaunchStory({
    required this.id,
    required this.imageUrl,
    required this.storeTypeWire,
    required this.frequency,
    required this.duration,
    this.categoryId,
    this.productId,
    this.cta = '',
  });

  factory LaunchStory.fromJson(Map<String, dynamic> json) => LaunchStory(
    id: JsonRead.string(json['id']),
    imageUrl: JsonRead.string(json['image']),
    storeTypeWire: JsonRead.string(json['store_type']),
    categoryId: JsonRead.nullableString(json['category_id']),
    productId: JsonRead.nullableString(json['product_id']),
    cta: JsonRead.string(json['cta']),
    frequency: LaunchStoryFrequency.fromWire(
      JsonRead.nullableString(json['frequency']),
    ),
    duration: Duration(
      seconds: JsonRead.integer(json['duration_seconds'], 6).clamp(3, 15),
    ),
  );

  final String id;
  final String imageUrl;
  final String storeTypeWire;
  final String? categoryId;
  final String? productId;

  /// Bo'sh — ilovaning «Xaridlarga» matni.
  final String cta;
  final LaunchStoryFrequency frequency;
  final Duration duration;

  bool get isValid =>
      id.isNotEmpty && imageUrl.isNotEmpty && storeTypeWire.isNotEmpty;
}

class LaunchStoryApi {
  const LaunchStoryApi(this._client);

  final ApiClient _client;

  Future<List<LaunchStory>> list() async {
    final data = await _client.get(Api.launchStories);
    if (data is! List) return const [];
    return [
      for (final item in data)
        if (item is Map<String, dynamic>) LaunchStory.fromJson(item),
    ].where((story) => story.isValid).toList();
  }
}
