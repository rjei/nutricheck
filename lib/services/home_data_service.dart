import 'dart:async';

import 'package:flutter/material.dart';

import '../data/models/scan_record.dart';
import '../models/home_dashboard_data.dart';
import 'auth_service.dart';
import 'scan_history_service.dart';

class HomeDataService extends ChangeNotifier {
  static final HomeDataService _instance = HomeDataService._internal();
  factory HomeDataService() => _instance;
  static HomeDataService get instance => _instance;

  HomeDataService._internal() {
    _bindAuthAndHistory();
  }

  static const double _dailySodiumLimitMg = 2000.0;
  static const double _dailySugarLimitG = 50.0;

  StreamSubscription<List<ScanRecord>>? _recordsSub;
  String? _boundUid;

  List<ScanRecord> _records = const [];
  final List<DailyConsumptionLog> _todayLogs = [];
  final List<WeeklyTrendPoint> _weeklyTrendPoints = [];
  final List<DominantComponentItem> _dominantComponents = [];

  TrendPeriod _selectedPeriod = TrendPeriod.sevenDays;
  TrendMetric _selectedMetric = TrendMetric.adi;

  final _weeklyTrendStreamController =
      StreamController<List<WeeklyTrendPoint>>.broadcast();

  List<DailyConsumptionLog> get todayLogs => List.unmodifiable(_todayLogs);
  List<WeeklyTrendPoint> get weeklyTrendPoints =>
      List.unmodifiable(_weeklyTrendPoints);
  Stream<List<WeeklyTrendPoint>> get weeklyTrendStream =>
      _weeklyTrendStreamController.stream;
  List<DominantComponentItem> get dominantComponents =>
      List.unmodifiable(_dominantComponents);
  TrendPeriod get selectedPeriod => _selectedPeriod;
  TrendMetric get selectedMetric => _selectedMetric;
  RecentScanItem? get latestScanItem {
    if (_records.isEmpty) return null;
    final r = _records.first;
    final hh = r.scannedAt.hour.toString().padLeft(2, '0');
    final mm = r.scannedAt.minute.toString().padLeft(2, '0');
    return RecentScanItem(
      id: r.id,
      productName: r.product.name,
      brand: r.product.brand,
      imageUrl: r.product.imageUrl,
      formattedTime: '$hh:$mm',
      description: r.warning ?? 'Bebas aditif berisiko',
      grade: (r.product.nutriscoreGrade ?? '-').toUpperCase(),
      scannedAt: r.scannedAt,
    );
  }

  void _bindAuthAndHistory() {
    try {
      AuthService().addListener(_onAuthChanged);
      _onAuthChanged();
    } catch (_) {
      _recomputeDashboard();
    }
  }

  void _onAuthChanged() {
    final uid = AuthService().currentUser?.id;
    if (uid == _boundUid) return;
    _boundUid = uid;
    _recordsSub?.cancel();
    _recordsSub = null;

    if (uid == null || uid.trim().isEmpty) {
      _records = const [];
      _recomputeDashboard();
      return;
    }

    try {
      _recordsSub =
          ScanHistoryService.instance.streamRecords(limit: 200).listen(
        (records) {
          _records = records;
          _recomputeDashboard();
        },
        onError: (_) {
          _records = const [];
          _recomputeDashboard();
        },
      );
    } catch (_) {
      _recomputeDashboard();
    }
  }

  Future<void> refresh() async {
    try {
      final records = await ScanHistoryService.instance.getRecords(limit: 200);
      _records = records;
      _recomputeDashboard();
    } catch (_) {}
  }

  void setTrendPeriod(TrendPeriod period) {
    if (_selectedPeriod == period) return;
    _selectedPeriod = period;
    _recomputeTrendPoints();
    notifyListeners();
  }

  void setTrendMetric(TrendMetric metric) {
    if (_selectedMetric == metric) return;
    _selectedMetric = metric;
    _recomputeTrendPoints();
    notifyListeners();
  }

  void setTestRecords(List<ScanRecord> records) {
    _records = List<ScanRecord>.from(records);
    _recomputeDashboard();
  }

  DailyAdiSummary get dailyAdiSummary {
    if (_todayLogs.isEmpty) {
      return DailyAdiSummary.fromPercentage(0.0);
    }
    final double totalPercent = _todayLogs.fold(
      0.0,
      (sum, item) => sum + item.adiContributionPercentage,
    );
    return DailyAdiSummary.fromPercentage(totalPercent);
  }

  /// Menghitung kontribusi persentase beban harian (ADI + gula + natrium) satu produk.
  static double calculateRecordAdiContribution(ScanRecord record) {
    final nutrition = record.product.nutrition;
    final sodiumPct =
        ((nutrition.sodiumMg ?? 0.0) / _dailySodiumLimitMg) * 100.0;
    final sugarPct = ((nutrition.sugarsG ?? 0.0) / _dailySugarLimitG) * 100.0;

    final additivePenalty = switch (record.riskLevel.toLowerCase()) {
      'bahaya' => 25.0,
      'waspada' => 12.0,
      _ => record.additiveCodes.isNotEmpty ? 4.0 : 0.0,
    };

    final combined = (sodiumPct * 0.35) + (sugarPct * 0.35) + additivePenalty;
    return combined.clamp(0.0, 100.0);
  }

  DateTime _effectiveDate(ScanRecord record) =>
      record.consumedAt ?? record.scannedAt;

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  void _recomputeDashboard() {
    final now = DateTime.now();
    final consumedToday = _records.where((r) {
      if (!r.isConsumed) return false;
      return _isSameDay(_effectiveDate(r), now);
    }).toList();

    _todayLogs
      ..clear()
      ..addAll(
        consumedToday.map((record) {
          final nutrition = record.product.nutrition;
          return DailyConsumptionLog(
            id: record.id,
            productName: record.product.name,
            brand: record.product.brand,
            timestamp: _effectiveDate(record),
            adiContributionPercentage: calculateRecordAdiContribution(record),
            sodiumMg: nutrition.sodiumMg ?? 0.0,
            sugarGram: nutrition.sugarsG ?? 0.0,
            additiveRiskScore: switch (record.riskLevel.toLowerCase()) {
              'bahaya' => 3,
              'waspada' => 2,
              _ => 1,
            },
          );
        }),
      );

    _recomputeTrendPoints();
    _recomputeDominantComponents(consumedToday);
    notifyListeners();
  }

  void _recomputeTrendPoints() {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final totalDays = _selectedPeriod.days;
    final consumed = _records.where((r) => r.isConsumed).toList();

    _weeklyTrendPoints.clear();
    for (int i = 0; i < totalDays; i++) {
      final offset = totalDays - 1 - i;
      final date = todayStart.subtract(Duration(days: offset));
      final dayRecords = consumed
          .where((r) => _isSameDay(_effectiveDate(r), date))
          .toList();

      final double value = switch (_selectedMetric) {
        TrendMetric.adi => dayRecords
            .fold(0.0, (sum, r) => sum + calculateRecordAdiContribution(r))
            .clamp(0.0, 100.0),
        TrendMetric.sugar => dayRecords.fold(
            0.0,
            (sum, r) => sum + (r.product.nutrition.sugarsG ?? 0.0),
          ),
        TrendMetric.sodium => dayRecords.fold(
            0.0,
            (sum, r) => sum + (r.product.nutrition.sodiumMg ?? 0.0),
          ),
      };

      _weeklyTrendPoints.add(
        WeeklyTrendPoint(
          dayIndex: i,
          dayLabel: _formatDayLabel(date, totalDays, i),
          value: value,
          isToday: offset == 0,
          date: date,
        ),
      );
    }

    if (!_weeklyTrendStreamController.isClosed) {
      _weeklyTrendStreamController.add(_weeklyTrendPoints);
    }
  }

  String _formatDayLabel(DateTime date, int totalDays, int index) {
    if (totalDays <= 7) {
      const days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
      return days[date.weekday - 1];
    }
    if (index == totalDays - 1) return 'Hari Ini';
    if (index == 0 || index % 7 == 0) {
      return '${date.day}/${date.month}';
    }
    return '';
  }

  void _recomputeDominantComponents(List<ScanRecord> consumedToday) {
    _dominantComponents.clear();
    if (consumedToday.isEmpty) {
      return;
    }

    double totalSodiumMg = 0.0;
    double totalSugarG = 0.0;
    final Map<String, int> additiveCounts = {};
    int riskyAdditiveProducts = 0;

    for (final record in consumedToday) {
      final nutrition = record.product.nutrition;
      totalSodiumMg += nutrition.sodiumMg ?? 0.0;
      totalSugarG += nutrition.sugarsG ?? 0.0;
      for (final code in record.additiveCodes) {
        additiveCounts[code] = (additiveCounts[code] ?? 0) + 1;
      }
      if (record.riskLevel == 'bahaya' || record.riskLevel == 'waspada') {
        riskyAdditiveProducts++;
      }
    }

    final sodiumPct =
        ((totalSodiumMg / _dailySodiumLimitMg) * 100.0).clamp(0.0, 100.0);
    final sugarPct =
        ((totalSugarG / _dailySugarLimitG) * 100.0).clamp(0.0, 100.0);
    final totalAdditives =
        additiveCounts.values.fold(0, (sum, count) => sum + count);
    final additivePct =
        ((totalAdditives * 12.0) + (riskyAdditiveProducts * 15.0))
            .clamp(0.0, 100.0);

    final topCodes = additiveCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final additiveDesc = topCodes.isEmpty
        ? 'Tidak ada aditif tercatat'
        : 'Terdeteksi: ${topCodes.take(3).map((e) => e.key).join(', ')}';

    final candidates = <DominantComponentItem>[
      DominantComponentItem(
        id: 'natrium',
        name: 'Natrium',
        description: '${totalSodiumMg.round()} mg dari batas 2000 mg/hari',
        percentage: sodiumPct,
        status: _statusForPct(sodiumPct),
        icon: Icons.grain_rounded,
        iconBackgroundColor: const Color(0xFFF0FDF4),
        iconColor: const Color(0xFF15803D),
      ),
      DominantComponentItem(
        id: 'gula',
        name: 'Gula Bebas',
        description: '${totalSugarG.toStringAsFixed(1)} g dari batas 50 g/hari',
        percentage: sugarPct,
        status: _statusForPct(sugarPct),
        icon: Icons.cookie_outlined,
        iconBackgroundColor: const Color(0xFFFFFBEB),
        iconColor: const Color(0xFFB45309),
      ),
      DominantComponentItem(
        id: 'aditif',
        name: 'Zat Aditif',
        description: additiveDesc,
        percentage: additivePct,
        status: _statusForPct(additivePct),
        icon: Icons.science_outlined,
        iconBackgroundColor: const Color(0xFFF0FDFA),
        iconColor: const Color(0xFF0F766E),
      ),
    ];

    candidates.sort((a, b) => b.percentage.compareTo(a.percentage));
    _dominantComponents.addAll(candidates);
  }

  ComponentStatusType _statusForPct(double pct) {
    if (pct <= 20) return ComponentStatusType.sangatRendah;
    if (pct <= 50) return ComponentStatusType.aman;
    if (pct <= 80) return ComponentStatusType.stabil;
    return ComponentStatusType.waspada;
  }

  void addConsumptionLog(DailyConsumptionLog log) {
    _todayLogs.add(log);
    notifyListeners();
  }

  void updateWeeklyTrend(List<WeeklyTrendPoint> newPoints) {
    _weeklyTrendPoints.clear();
    _weeklyTrendPoints.addAll(newPoints);
    if (!_weeklyTrendStreamController.isClosed) {
      _weeklyTrendStreamController.add(_weeklyTrendPoints);
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _recordsSub?.cancel();
    _weeklyTrendStreamController.close();
    super.dispose();
  }
}
