import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/booking_messages.dart';
import '../models/weather.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import 'admin_ui.dart';

/// The trip's marine forecast and the experimental AI risk assessment for the selected departure date.
/// [date] is the date chosen in the booking panel; while it is null the server's first bookable day is shown.
class WeatherCard extends StatefulWidget {
  const WeatherCard({super.key, required this.tripId, required this.apiClient, required this.date});

  final int tripId;
  final ApiClient apiClient;
  final ValueListenable<DateTime?> date;

  @override
  State<WeatherCard> createState() => _WeatherCardState();
}

class _WeatherCardState extends State<WeatherCard> {
  TripWeather? _weather;
  String? _recommendation;
  bool _recommending = false;
  bool _failed = false;
  bool _loading = false;
  int _requestNumber = 0;
  DateTime? _requestedDate;
  String? _language;

  @override
  void initState() {
    super.initState();
    widget.date.addListener(_onDateChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final language = AppLocalizations.of(context).localeName;
    if (language != _language) {
      _language = language;
      _load();
    }
  }

  @override
  void didUpdateWidget(WeatherCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.date != widget.date) {
      oldWidget.date.removeListener(_onDateChanged);
      widget.date.addListener(_onDateChanged);
    }
  }

  @override
  void dispose() {
    widget.date.removeListener(_onDateChanged);
    super.dispose();
  }

  void _onDateChanged() {
    final wanted = widget.date.value;
    // A request without a date is answered for the first bookable day; it reloads itself if that is not the one.
    if (wanted == null || (_loading && _requestedDate == null)) {
      return;
    }
    final shown = _requestedDate ?? _weather?.requestedDate;
    if (shown == null || !DateUtils.isSameDay(wanted, shown)) {
      _load();
    }
  }

  /// Fetches the forecast and risk level, which the server answers at once, then the slower AI recommendation.
  /// Only the answers to the latest request are shown.
  Future<void> _load() async {
    final number = ++_requestNumber;
    final date = widget.date.value;
    _requestedDate = date;
    setState(() {
      _loading = true;
      _failed = false;
      _recommendation = null;
      _recommending = false;
    });
    try {
      final weather = await widget.apiClient
          .fetchTripWeather(widget.tripId, date: date, language: _language!, recommendation: false);
      if (!mounted || number != _requestNumber) {
        return;
      }
      setState(() {
        _weather = weather;
        _loading = false;
        _recommending = weather.status == WeatherStatus.assessed;
      });
      final wanted = widget.date.value;
      if (wanted != null && !DateUtils.isSameDay(wanted, weather.requestedDate)) {
        await _load();
      } else if (_recommending) {
        await _loadRecommendation(number, weather.requestedDate);
      }
    } on ApiException {
      if (!mounted || number != _requestNumber) {
        return;
      }
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  /// Without a recommendation (an error, or one the service dropped), the app's advice for the risk level is shown.
  Future<void> _loadRecommendation(int number, DateTime date) async {
    String? recommendation;
    try {
      final weather = await widget.apiClient.fetchTripWeather(widget.tripId, date: date, language: _language!);
      recommendation = weather.recommendation;
    } on ApiException {
      recommendation = null;
    }
    if (!mounted || number != _requestNumber) {
      return;
    }
    setState(() {
      _recommendation = recommendation;
      _recommending = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final weather = _weather;
    final Widget body;
    if (_loading) {
      body = Row(
        children: [
          const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: Text(l10n.weatherLoading)),
        ],
      );
    } else if (_failed || weather == null) {
      body = _Unavailable(message: l10n.weatherLoadFailed, onRetry: _load);
    } else {
      body = _WeatherBody(
        weather: weather,
        recommendation: _recommendation,
        recommending: _recommending,
        onRetry: _load,
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.waves_outlined, color: AppColors.ocean),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: Text(l10n.weatherTitle, style: Theme.of(context).textTheme.titleMedium)),
                if (!_loading && weather != null && !_failed) _RiskPill(risk: weather.risk),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Semantics(liveRegion: true, child: body),
            const SizedBox(height: AppSpacing.md),
            InfoNote(message: l10n.weatherAiNote, icon: Icons.auto_awesome_outlined),
          ],
        ),
      ),
    );
  }
}

class _WeatherBody extends StatelessWidget {
  const _WeatherBody({
    required this.weather,
    required this.recommendation,
    required this.recommending,
    required this.onRetry,
  });

  final TripWeather weather;
  final String? recommendation;
  final bool recommending;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final units = _Units(l10n);
    final statusMessage = _statusMessage(weather.status, l10n);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.weatherForTrip(
            formatDay(weather.requestedDate, l10n),
            formatSaudiTime(weather.departureAt, l10n),
            formatSaudiTime(weather.returnAt, l10n),
          ),
          style: textTheme.bodyMedium?.copyWith(color: AppColors.muted),
        ),
        if (weather.hours.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              _Metric(
                icon: Icons.thermostat_outlined,
                label: l10n.weatherTemperature,
                value: units.range(weather.range((h) => h.temperatureC), 0, l10n.weatherCelsius),
              ),
              const SizedBox(width: AppSpacing.sm),
              _Metric(
                icon: Icons.air,
                label: l10n.weatherWind,
                value: units.range(weather.range((h) => h.windKmh), 0, l10n.weatherKmh),
              ),
              const SizedBox(width: AppSpacing.sm),
              _Metric(
                icon: Icons.waves,
                label: l10n.weatherWaves,
                value: units.range(weather.range((h) => h.waveM), 1, l10n.weatherMetres),
              ),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        if (statusMessage != null)
          _Unavailable(message: statusMessage, onRetry: weather.retryable ? onRetry : null)
        else if (recommending)
          Row(
            children: [
              const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(l10n.weatherWritingRecommendation,
                    style: textTheme.bodyMedium?.copyWith(color: AppColors.muted)),
              ),
            ],
          )
        else
          Text(
            recommendation ?? _fallbackAdvice(weather.risk, l10n),
            style: textTheme.bodyLarge?.copyWith(color: AppColors.ink),
          ),
        if (weather.hours.isNotEmpty || weather.attribution != null) _Details(weather: weather, units: units),
      ],
    );
  }

  static String? _statusMessage(WeatherStatus status, AppLocalizations l10n) => switch (status) {
        WeatherStatus.assessed => null,
        WeatherStatus.locationUnavailable => l10n.weatherLocationUnavailable,
        WeatherStatus.forecastUnavailable => l10n.weatherForecastUnavailable,
        WeatherStatus.weatherUnavailable => l10n.weatherServiceUnavailable,
        WeatherStatus.insufficientData => l10n.weatherInsufficientData,
        WeatherStatus.aiUnavailable => l10n.weatherAiUnavailable,
      };

  static String _fallbackAdvice(WeatherRisk risk, AppLocalizations l10n) => switch (risk) {
        WeatherRisk.lowerRisk => l10n.weatherAdviceLower,
        WeatherRisk.caution => l10n.weatherAdviceCaution,
        WeatherRisk.highRisk => l10n.weatherAdviceHigh,
        WeatherRisk.unknown => l10n.weatherAdviceUnknown,
      };
}

class _RiskPill extends StatelessWidget {
  const _RiskPill({required this.risk});

  final WeatherRisk risk;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (label, icon, color) = switch (risk) {
      WeatherRisk.lowerRisk => (l10n.weatherRiskLower, Icons.check_circle_outline, AppColors.success),
      WeatherRisk.caution => (l10n.weatherRiskCaution, Icons.warning_amber_outlined, AppColors.gold),
      WeatherRisk.highRisk => (l10n.weatherRiskHigh, Icons.dangerous_outlined, AppColors.error),
      WeatherRisk.unknown => (l10n.weatherRiskUnknown, Icons.help_outline, AppColors.muted),
    };
    return StatusPill(label: label, icon: icon, color: color);
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Expanded(
      child: DecoratedBox(
        decoration: BoxDecoration(color: AppColors.surfaceMuted, borderRadius: BorderRadius.circular(AppRadius.md)),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm + 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 20, color: AppColors.ocean),
              const SizedBox(height: AppSpacing.xs),
              Text(label, style: textTheme.bodySmall?.copyWith(color: AppColors.muted)),
              // One line at any width: a wrapped unit would break inside "km/h".
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.weather, required this.units});

  final TripWeather weather;
  final _Units units;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final small = Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.muted);
    final retrievedAt = weather.retrievedAt;
    final point = weather.forecastPoint;
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: AppSpacing.sm),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        title: Text(l10n.weatherDetails, style: Theme.of(context).textTheme.titleSmall),
        children: [
          if (weather.hours.isNotEmpty) _HourlyTable(hours: weather.hours, units: units),
          const SizedBox(height: AppSpacing.sm),
          if (weather.stale) Text(l10n.weatherStale, style: small?.copyWith(color: AppColors.gold)),
          if (point != null)
            Text(weather.approximate ? l10n.weatherApproximate(point) : l10n.weatherForecastPoint(point), style: small),
          if (weather.attribution != null) Text(weather.attribution!, style: small),
          if (retrievedAt != null)
            Text(
              l10n.weatherRetrieved('${formatSaudiDay(retrievedAt, l10n)} ${formatSaudiTime(retrievedAt, l10n)}'),
              style: small,
            ),
          if (weather.aiModel != null) Text(l10n.weatherModel(weather.aiModel!), style: small),
        ],
      ),
    );
  }
}

class _HourlyTable extends StatelessWidget {
  const _HourlyTable({required this.hours, required this.units});

  final List<HourlyWeather> hours;
  final _Units units;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final header = Theme.of(context).textTheme.labelMedium?.copyWith(color: AppColors.muted);
    final cell = Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.ink);
    TableRow row(List<String> values, TextStyle? style) => TableRow(
          children: [
            for (final value in values)
              Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(value, style: style)),
          ],
        );
    return Table(
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        row([
          l10n.weatherHourLabel,
          l10n.weatherTemperature,
          l10n.weatherWind,
          l10n.weatherGusts,
          l10n.weatherWaves,
          l10n.weatherRain
        ], header),
        for (final hour in hours)
          row([
            formatSaudiTime(hour.time, l10n),
            units.value(hour.temperatureC, 0, l10n.weatherCelsius),
            units.value(hour.windKmh, 0, l10n.weatherKmh),
            units.value(hour.gustKmh, 0, l10n.weatherKmh),
            units.value(hour.waveM, 1, l10n.weatherMetres),
            units.value(hour.rainMm, 1, l10n.weatherMillimetres),
          ], cell),
      ],
    );
  }
}

class _Unavailable extends StatelessWidget {
  const _Unavailable({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        const Icon(Icons.cloud_off_outlined, color: AppColors.muted),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: Text(message)),
        if (onRetry != null) TextButton(onPressed: onRetry, child: Text(l10n.retry)),
      ],
    );
  }
}

/// Measurements in the app language, with their unit. Missing values show as a dash.
class _Units {
  _Units(this.l10n);

  final AppLocalizations l10n;

  String _number(double value, int digits) =>
      NumberFormat.decimalPatternDigits(locale: l10n.localeName, decimalDigits: digits).format(value);

  String value(double? value, int digits, String Function(String) unit) =>
      value == null ? '–' : unit(_number(value, digits));

  String range(ValueRange? range, int digits, String Function(String) unit) {
    if (range == null) {
      return '–';
    }
    final low = _number(range.min, digits);
    final high = _number(range.max, digits);
    return unit(low == high ? high : '$low–$high');
  }
}
