import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../models/pricing_model.dart';

class PricingRepository {
  final Dio _dio = DioClient().dio;

  /// Fetch content plan pricing from API
  /// [currency] - Currency code: "LAK" (default), "THB", "USD"
  Future<ContentPlanPricingResponse> getContentPlanPricing({
    String currency = 'LAK',
  }) async {
    try {
      final response = await _dio.get(
        '/content-plans/pricing',
        queryParameters: {'currency': currency},
      );
      return ContentPlanPricingResponse.fromJson(response.data);
    } on DioException catch (e) {
      // Return default pricing if API fails
      print('⚠️ Failed to fetch pricing: ${e.message}');
      return _getDefaultPricing(currency);
    }
  }

  /// Default fallback pricing (LAK)
  ContentPlanPricingResponse _getDefaultPricing(String currency) {
    final symbol = currency == 'THB' ? '฿' : (currency == 'USD' ? '\$' : '₭');
    
    return ContentPlanPricingResponse(
      currency: currency,
      currencySymbol: symbol,
      durations: const [
        DurationOption(id: '3_days', label: '3 Days', days: 3, isFree: true, sortOrder: 1),
        DurationOption(id: '7_days', label: '1 Week', days: 7, isFree: false, sortOrder: 2),
        DurationOption(id: '1_month', label: '1 Month', days: 30, isFree: false, sortOrder: 3),
      ],
      frequencies: const [
        FrequencyOption(id: 'light', name: 'Light', postsPerDay: 1, postingTimes: ['19:00'], isPopular: false),
        FrequencyOption(id: 'medium', name: 'Medium', postsPerDay: 2, postingTimes: ['09:00', '19:00'], isPopular: true),
        FrequencyOption(id: 'heavy', name: 'Heavy', postsPerDay: 3, postingTimes: ['09:00', '13:00', '19:00'], isPopular: false),
      ],
      pricing: [
        // 3 Days (FREE)
        const PricingEntry(durationId: '3_days', frequencyId: 'light', price: 0, priceFormatted: 'FREE', totalPosts: 3, isFree: true),
        const PricingEntry(durationId: '3_days', frequencyId: 'medium', price: 0, priceFormatted: 'FREE', totalPosts: 6, isFree: true),
        const PricingEntry(durationId: '3_days', frequencyId: 'heavy', price: 0, priceFormatted: 'FREE', totalPosts: 9, isFree: true),
        // 1 Week
        PricingEntry(durationId: '7_days', frequencyId: 'light', price: currency == 'LAK' ? 200000 : (currency == 'THB' ? 350 : 9.99), priceFormatted: currency == 'LAK' ? '200,000 ₭' : (currency == 'THB' ? '฿350' : '\$9.99'), totalPosts: 7, isFree: false),
        PricingEntry(durationId: '7_days', frequencyId: 'medium', price: currency == 'LAK' ? 300000 : (currency == 'THB' ? 550 : 14.99), priceFormatted: currency == 'LAK' ? '300,000 ₭' : (currency == 'THB' ? '฿550' : '\$14.99'), totalPosts: 14, isFree: false, isPopular: true),
        PricingEntry(durationId: '7_days', frequencyId: 'heavy', price: currency == 'LAK' ? 400000 : (currency == 'THB' ? 700 : 19.99), priceFormatted: currency == 'LAK' ? '400,000 ₭' : (currency == 'THB' ? '฿700' : '\$19.99'), totalPosts: 21, isFree: false),
        // 1 Month
        PricingEntry(durationId: '1_month', frequencyId: 'light', price: currency == 'LAK' ? 600000 : (currency == 'THB' ? 1100 : 29.99), priceFormatted: currency == 'LAK' ? '600,000 ₭' : (currency == 'THB' ? '฿1,100' : '\$29.99'), totalPosts: 30, isFree: false),
        PricingEntry(durationId: '1_month', frequencyId: 'medium', price: currency == 'LAK' ? 1000000 : (currency == 'THB' ? 1800 : 49.99), priceFormatted: currency == 'LAK' ? '1,000,000 ₭' : (currency == 'THB' ? '฿1,800' : '\$49.99'), totalPosts: 60, isFree: false),
        PricingEntry(durationId: '1_month', frequencyId: 'heavy', price: currency == 'LAK' ? 1400000 : (currency == 'THB' ? 2500 : 69.99), priceFormatted: currency == 'LAK' ? '1,400,000 ₭' : (currency == 'THB' ? '฿2,500' : '\$69.99'), totalPosts: 90, isFree: false),
      ],
    );
  }
}

