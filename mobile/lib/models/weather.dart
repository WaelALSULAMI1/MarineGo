import 'booking.dart';

enum WeatherRisk {
  lowerRisk('LOWER_RISK'),
  caution('CAUTION'),
  highRisk('HIGH_RISK'),
  unknown('UNKNOWN');

  const WeatherRisk(this.apiValue);

  final String apiValue;

  static WeatherRisk fromApi(String value) =>
      values.firstWhere((risk) => risk.apiValue == value, orElse: () => WeatherRisk.unknown);
}

/// Why the assessment has, or has not, a risk level. Unrecognised values count as an unavailable service.
enum WeatherStatus {
  assessed('ASSESSED'),
  locationUnavailable('LOCATION_UNAVAILABLE'),
  forecastUnavailable('FORECAST_UNAVAILABLE'),
  weatherUnavailable('WEATHER_UNAVAILABLE'),
  insufficientData('INSUFFICIENT_DATA'),
  aiUnavailable('AI_UNAVAILABLE');

  const WeatherStatus(this.apiValue);

  final String apiValue;

  static WeatherStatus fromApi(String value) =>
      values.firstWhere((status) => status.apiValue == value, orElse: () => WeatherStatus.weatherUnavailable);
}

class HourlyWeather {
  HourlyWeather.fromJson(Map<String, dynamic> json)
      : time = DateTime.parse(json['time'] as String),
        temperatureC = (json['temperature_c'] as num?)?.toDouble(),
        windKmh = (json['wind_speed_kmh'] as num?)?.toDouble(),
        gustKmh = (json['wind_gusts_kmh'] as num?)?.toDouble(),
        waveM = (json['wave_height_m'] as num?)?.toDouble(),
        rainMm = (json['precipitation_mm'] as num?)?.toDouble();

  final DateTime time;
  final double? temperatureC;
  final double? windKmh;
  final double? gustKmh;
  final double? waveM;
  final double? rainMm;
}

/// The lowest and highest known value of one measurement over the trip.
typedef ValueRange = ({double min, double max});

/// `GET /trips/{id}/weather`: the trip's forecast hours and the experimental AI risk assessment.
class TripWeather {
  TripWeather.fromJson(Map<String, dynamic> json)
      : requestedDate = parseApiDate(json['requested_date'] as String),
        departureAt = DateTime.parse(json['departure_at'] as String),
        returnAt = DateTime.parse(json['return_at'] as String),
        status = WeatherStatus.fromApi(json['status'] as String),
        retryable = json['retryable'] as bool,
        risk = WeatherRisk.fromApi(json['overall_risk'] as String),
        recommendation = (json['ai'] as Map<String, dynamic>?)?['recommendation'] as String?,
        aiModel = (json['ai'] as Map<String, dynamic>?)?['model'] as String?,
        attribution = json['source_attribution'] as String?,
        retrievedAt = json['retrieved_at'] == null ? null : DateTime.parse(json['retrieved_at'] as String),
        stale = json['stale'] as bool,
        forecastPoint = (json['forecast_location'] as Map<String, dynamic>?)?['reference_name'] as String?,
        approximate = (json['forecast_location'] as Map<String, dynamic>?)?['approximate'] as bool? ?? false,
        hours = [
          for (final hour in json['measurements'] as List<dynamic>)
            HourlyWeather.fromJson(hour as Map<String, dynamic>),
        ];

  final DateTime requestedDate;
  final DateTime departureAt;
  final DateTime returnAt;
  final WeatherStatus status;
  final bool retryable;
  final WeatherRisk risk;
  final String? recommendation;
  final String? aiModel;
  final String? attribution;
  final DateTime? retrievedAt;
  final bool stale;
  final String? forecastPoint;
  final bool approximate;
  final List<HourlyWeather> hours;

  ValueRange? range(double? Function(HourlyWeather hour) value) {
    final known = hours.map(value).whereType<double>().toList();
    if (known.isEmpty) {
      return null;
    }
    known.sort();
    return (min: known.first, max: known.last);
  }
}
