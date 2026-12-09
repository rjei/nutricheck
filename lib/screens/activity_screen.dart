import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../constants/app_colors.dart';
import '../constants/routes.dart';
import '../data/models/product.dart';
import '../data/models/scan_record.dart';
import '../models/activity_product.dart';
import '../services/favorite_service.dart';
import '../services/scan_history_service.dart';
import '../widgets/app_header.dart';
import '../widgets/searchbar.dart';

class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  final TextEditingController _searchController = TextEditingController();
  HistoryFilter _selectedFilter = HistoryFilter.semua;
  String? _timeFilter;
  ProductSafety? _statusFilter;
  String? _nutritionFilter;
  bool _isAdvancedFilterOpen = false;

  @override
  void initState() {
    super.initState();
    FavoriteService.instance.initialize();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<ScanRecord> _filterRecords(List<ScanRecord> records) {
    final query = _searchController.text.trim().toLowerCase();
    final now = DateTime.now();
    return records.where((record) {
      final product = record.toActivityProduct();
      final searchable =
          '${product.title} ${product.brand} ${product.warning ?? ''} ${record.additiveCodes.join(' ')}'
              .toLowerCase();
      final matchesSearch = query.isEmpty || searchable.contains(query);
      final matchesFilter = switch (_selectedFilter) {
        HistoryFilter.semua || HistoryFilter.favorit => true,
        HistoryFilter.dikonsumsi => product.isConsumed,
        HistoryFilter.bahaya => product.safety == ProductSafety.bahaya,
        HistoryFilter.waspada => product.safety == ProductSafety.waspada,
        HistoryFilter.aman => product.safety == ProductSafety.aman,
      };
      final matchesTime = switch (_timeFilter) {
        'Hari Ini' => product.date.year == now.year &&
            product.date.month == now.month &&
            product.date.day == now.day,
        'Minggu Ini' => now.difference(product.date).inDays < 7 &&
            product.date.isBefore(now.add(const Duration(days: 1))),
        'Bulan Ini' =>
          product.date.year == now.year && product.date.month == now.month,
        _ => true,
      };
      final matchesStatus =
          _statusFilter == null || product.safety == _statusFilter;
      final matchesNutrition = switch (_nutritionFilter) {
        'Gula Tinggi' => product.sugar >= 20,
        'Natrium Tinggi' => product.sodium >= 500,
        'Pengawet Sintetis' =>
          product.warning?.toLowerCase().contains('pengawet') ?? false,
        _ => true,
      };
      return matchesSearch &&
          matchesFilter &&
          matchesTime &&
          matchesStatus &&
          matchesNutrition;
    }).toList();
  }

  List<ScanRecord> _recordsForGroup(List<ScanRecord> records, int dayOffset) {
    final now = DateTime.now();
    final target = now.subtract(Duration(days: dayOffset));
    return records.where((record) {
      final date = record.scannedAt;
      return date.year == target.year &&
          date.month == target.month &&
          date.day == target.day;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const AppHeader(
        showDefaultActions: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: _buildSearchAndFilters(),
            ),
            Expanded(
              child: _selectedFilter == HistoryFilter.favorit
                  ? _buildFavoritesView()
                  : _buildHistoryStreamView(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryStreamView() {
    return StreamBuilder<List<ScanRecord>>(
      stream: ScanHistoryService.instance.streamRecords(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          );
        }

        final allRecords = snapshot.data ?? const <ScanRecord>[];
        final allActivityProducts =
            allRecords.map((r) => r.toActivityProduct()).toList();
        final filtered = _filterRecords(allRecords);

        final today = _recordsForGroup(filtered, 0);
        final yesterday = _recordsForGroup(filtered, 1);
        final todayIds = today.map((e) => e.id).toSet();
        final yesterdayIds = yesterday.map((e) => e.id).toSet();
        final now = DateTime.now();
        final month = filtered.where((record) {
          final date = record.scannedAt;
          return date.year == now.year &&
              date.month == now.month &&
              !todayIds.contains(record.id) &&
              !yesterdayIds.contains(record.id);
        }).toList();
        final monthIds = month.map((e) => e.id).toSet();
        final older = filtered
            .where((record) =>
                !todayIds.contains(record.id) &&
                !yesterdayIds.contains(record.id) &&
                !monthIds.contains(record.id))
            .toList();

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              sliver: SliverToBoxAdapter(
                child: _SummaryCard(products: allActivityProducts),
              ),
            ),
            if (filtered.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: _EmptyHistory(),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    if (today.isNotEmpty) _buildGroup('Hari Ini', today),
                    if (yesterday.isNotEmpty)
                      _buildGroup('Kemarin', yesterday),
                    if (month.isNotEmpty) _buildGroup('Bulan Ini', month),
                    if (older.isNotEmpty) _buildGroup('Sebelumnya', older),
                  ]),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildFavoritesView() {
    return ListenableBuilder(
      listenable: FavoriteService.instance,
      builder: (context, _) {
        final query = _searchController.text.trim().toLowerCase();
        final favorites = FavoriteService.instance.favorites.where((product) {
          if (query.isEmpty) return true;
          final searchable =
              '${product.name} ${product.brand ?? ''} ${product.barcode}'
                  .toLowerCase();
          return searchable.contains(query);
        }).toList();

        if (favorites.isEmpty) {
          return const _EmptyHistory(
            title: 'Belum ada produk favorit',
            subtitle:
                'Tekan ikon hati di halaman detail produk untuk menyimpannya ke favorit.',
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          itemCount: favorites.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final product = favorites[index];
            return _FavoriteHistoryCard(
              product: product,
              onTap: () =>
                  AppRoutes.pushProductDetail(context, product: product),
              onRemove: () => FavoriteService.instance.removeFavorite(product),
            );
          },
        );
      },
    );
  }

  Widget _buildSearchAndFilters() {
    final labels = <String>[
      'Semua',
      'Favorit',
      'Dikonsumsi',
      'Bahaya',
      'Waspada',
      'Aman',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Riwayat', style: _text(23, FontWeight.w700)),
        const SizedBox(height: 12),
        CustomSearchBar(
          controller: _searchController,
          onChanged: (_) => setState(() {}),
          onClear: () {
            _searchController.clear();
            setState(() {});
          },
          onFilterTap: () => setState(() => _isAdvancedFilterOpen = !_isAdvancedFilterOpen),
          hintText: 'Cari produk, merek, atau zat aditif...',
          showTrailingFilter: true,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 34,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: labels.length,
                  separatorBuilder: (context, index) => const SizedBox(width: 8),
                  itemBuilder: (_, index) => _FilterChip(
                    label: labels[index],
                    selected: _selectedFilter.index == index,
                    onTap: () => setState(
                      () => _selectedFilter = HistoryFilter.values[index],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: () => setState(() => _isAdvancedFilterOpen = !_isAdvancedFilterOpen),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                height: 34,
                width: 40,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Icon(
                  Icons.filter_list_rounded,
                  color: AppColors.primaryAccent,
                  size: 19,
                ),
              ),
            ),
          ],
        ),
        AnimatedCrossFade(
          firstChild: const SizedBox.shrink(),
          secondChild: _buildAdvancedFilterPanel(),
          crossFadeState: _isAdvancedFilterOpen
              ? CrossFadeState.showSecond
              : CrossFadeState.showFirst,
          duration: const Duration(milliseconds: 200),
        ),
      ],
    );
  }

  Widget _buildGroup(String title, List<ScanRecord> records) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$title (${records.length} Produk)',
                style: _text(14, FontWeight.w700),
              ),
              Text(
                '${records.length} PRODUK',
                style: _text(9, FontWeight.w600, AppColors.textMuted),
              ),
            ],
          ),
        ),
        ...records.map(
          (record) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _HistoryItemCard(
              product: record.toActivityProduct(),
              onConsumedChanged: (value) =>
                  ScanHistoryService.instance.setConsumed(record.id, value),
              onTap: () => AppRoutes.pushProductDetail(
                context,
                product: record.product,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildAdvancedFilterPanel() {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C000000),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Filter Lanjutan',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF191C1E),
                ),
              ),
              TextButton(
                onPressed: () => setState(() {
                  _timeFilter = null;
                  _statusFilter = null;
                  _nutritionFilter = null;
                }),
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 0),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  'Reset',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF0F5132),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _advancedFilterGroup(
            'Waktu',
            ['Hari Ini', 'Minggu Ini', 'Bulan Ini'],
            _timeFilter,
            (value) => setState(() {
              _timeFilter = _timeFilter == value ? null : value;
            }),
          ),
          const SizedBox(height: 14),
          _advancedFilterGroup(
            'Status',
            ['Aman', 'Waspada', 'Bahaya'],
            _statusFilter == null ? null : _statusLabel(_statusFilter!),
            (value) => setState(() {
              final next = _statusFromLabel(value);
              _statusFilter = _statusFilter == next ? null : next;
            }),
          ),
          const SizedBox(height: 14),
          _advancedFilterGroup(
            'Masalah Nutrisi',
            ['Gula Tinggi', 'Natrium Tinggi', 'Pengawet Sintetis'],
            _nutritionFilter,
            (value) => setState(() {
              _nutritionFilter = _nutritionFilter == value ? null : value;
            }),
          ),
        ],
      ),
    );
  }

  Widget _advancedFilterGroup(
    String title,
    List<String> options,
    String? selected,
    ValueChanged<String> onSelected,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF3D4947),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: options.map((option) {
            final isSelected = selected == option;
            return ChoiceChip(
              label: Text(
                option,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected ? Colors.white : const Color(0xFF191C1E),
                ),
              ),
              selected: isSelected,
              selectedColor: const Color(0xFF0F5132),
              backgroundColor: const Color(0xFFF7F9FB),
              side: BorderSide(
                color: isSelected
                    ? const Color(0xFF0F5132)
                    : const Color(0xFFE2E8F0),
              ),
              onSelected: (_) => onSelected(option),
            );
          }).toList(),
        ),
      ],
    );
  }

  String _statusLabel(ProductSafety status) => switch (status) {
    ProductSafety.aman => 'Aman',
    ProductSafety.waspada => 'Waspada',
    ProductSafety.bahaya => 'Bahaya',
  };

  ProductSafety _statusFromLabel(String label) => switch (label) {
    'Aman' => ProductSafety.aman,
    'Waspada' => ProductSafety.waspada,
    _ => ProductSafety.bahaya,
  };

  TextStyle _text(
      double size,
      FontWeight weight, [
        Color color = AppColors.textPrimary,
      ]) =>
      GoogleFonts.plusJakartaSans(
        fontSize: size,
        fontWeight: weight,
        color: color,
      );
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryAccent : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? AppColors.primaryAccent : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final List<ActivityProduct> products;

  const _SummaryCard({required this.products});

  @override
  Widget build(BuildContext context) {
    final consumed = products.where((product) => product.isConsumed).toList();
    final safe = consumed
        .where((product) => product.safety == ProductSafety.aman)
        .length;
    final alert = consumed
        .where((product) => product.safety == ProductSafety.waspada)
        .length;
    final danger = consumed
        .where((product) => product.safety == ProductSafety.bahaya)
        .length;
    final total = consumed.length;
    final safePercent = total == 0 ? 0 : (safe / total * 100).round();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: AppColors.primarySurface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.analytics_outlined,
                  color: AppColors.primaryAccent,
                  size: 21,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Ringkasan Bulan Ini',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '$safePercent% Aman',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryAccent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Row(
              children: [
                _ProgressSegment(
                  value: safe,
                  total: total,
                  color: AppColors.primaryAccent,
                ),
                _ProgressSegment(
                  value: alert,
                  total: total,
                  color: const Color(0xFFFFB74D),
                ),
                _ProgressSegment(
                  value: danger,
                  total: total,
                  color: const Color(0xFFE57373),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _Legend('Aman', safe, total, AppColors.primaryAccent),
              _Legend('Waspada', alert, total, const Color(0xFFFFB74D)),
              _Legend('Bahaya', danger, total, const Color(0xFFE57373)),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProgressSegment extends StatelessWidget {
  final int value;
  final int total;
  final Color color;

  const _ProgressSegment({
    required this.value,
    required this.total,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Expanded(
    flex: value == 0 ? 1 : value,
    child: Container(
      height: 8,
      color:
      total == 0 || value == 0 ? color.withValues(alpha: 0.15) : color,
    ),
  );
}

class _Legend extends StatelessWidget {
  final String label;
  final int value;
  final int total;
  final Color color;

  const _Legend(this.label, this.value, this.total, this.color);

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 5),
      Text(
        '$label (${total == 0 ? 0 : (value / total * 100).round()}%)',
        style: GoogleFonts.plusJakartaSans(
          fontSize: 9,
          color: AppColors.textSecondary,
        ),
      ),
    ],
  );
}

class _HistoryItemCard extends StatelessWidget {
  final ActivityProduct product;
  final ValueChanged<bool> onConsumedChanged;
  final VoidCallback onTap;

  const _HistoryItemCard({
    required this.product,
    required this.onConsumedChanged,
    required this.onTap,
  });

  Color get _statusColor => switch (product.safety) {
    ProductSafety.aman => AppColors.primaryAccent,
    ProductSafety.waspada => const Color(0xFFFFB74D),
    ProductSafety.bahaya => const Color(0xFFE57373),
  };

  String get _statusLabel => switch (product.safety) {
    ProductSafety.aman => 'Aman',
    ProductSafety.waspada => 'Waspada',
    ProductSafety.bahaya => 'Bahaya',
  };

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: _cardDecoration(),
        clipBehavior: Clip.antiAlias,
        child: IntrinsicHeight(
          child: Row(
            children: [
              Container(width: 4, color: _statusColor),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 10, 8, 10),
                  child: Column(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: _statusColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              product.icon,
                              color: _statusColor,
                              size: 23,
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        product.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _statusColor.withValues(
                                          alpha: 0.14,
                                        ),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        _statusLabel,
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 8,
                                          fontWeight: FontWeight.w700,
                                          color: _statusColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${product.time} • ${product.location}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 9,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: AppColors.textMuted,
                          ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      Row(
                        children: [
                          _NutritionPill('Kalori', '${product.calories} kkal'),
                          _NutritionPill(
                            'Gula',
                            '${product.sugar} g',
                            warning: product.sugar >= 20,
                          ),
                          _NutritionPill(
                            product.fiber > 0 ? 'Serat' : 'Protein',
                            product.fiber > 0
                                ? '${product.fiber} g'
                                : '${product.protein} g',
                          ),
                          _NutritionPill(
                            'Natrium',
                            '${product.sodium} mg',
                            warning: product.sodium >= 500,
                          ),
                        ],
                      ),
                      if (product.warning != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFEEEE),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.warning_amber_rounded,
                                color: Color(0xFFE57373),
                                size: 15,
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  product.warning!,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 9,
                                    color: const Color(0xFFC62828),
                                    height: 1.3,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          SizedBox(
                            width: 25,
                            height: 25,
                            child: Checkbox(
                              value: product.isConsumed,
                              onChanged: (value) =>
                                  onConsumedChanged(value ?? false),
                              activeColor: AppColors.primaryAccent,
                              visualDensity: VisualDensity.compact,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                          ),
                          Text(
                            'Dikonsumsi',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 9,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NutritionPill extends StatelessWidget {
  final String label;
  final String value;
  final bool warning;

  const _NutritionPill(this.label, this.value, {this.warning = false});

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      margin: const EdgeInsets.only(right: 4),
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 3),
      decoration: BoxDecoration(
        color: warning ? const Color(0xFFFFF1F1) : const Color(0xFFF1F5FC),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 8,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color:
              warning ? const Color(0xFFC62828) : AppColors.textPrimary,
            ),
          ),
          if (warning)
            Text(
              'Tinggi',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 7,
                color: const Color(0xFFC62828),
              ),
            ),
        ],
      ),
    ),
  );
}

class _FavoriteHistoryCard extends StatelessWidget {
  const _FavoriteHistoryCard({
    required this.product,
    required this.onTap,
    required this.onRemove,
  });

  final Product product;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final subtitleParts = [
      if (product.brand != null && product.brand!.trim().isNotEmpty)
        product.brand!.trim(),
      if (product.nutrition.energyKcal != null)
        '${product.nutrition.energyKcal!.toStringAsFixed(0)} kkal',
      if (product.barcode.trim().isNotEmpty) product.barcode.trim(),
    ];
    final subtitle = subtitleParts.isEmpty
        ? 'Produk tersimpan'
        : subtitleParts.join(' • ');

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: _cardDecoration(),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: product.imageUrl != null &&
                      product.imageUrl!.trim().isNotEmpty
                  ? Image.network(
                      product.imageUrl!,
                      width: 46,
                      height: 46,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _fallbackThumb(),
                    )
                  : _fallbackThumb(),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onRemove,
              icon: const Icon(
                Icons.favorite_rounded,
                color: AppColors.primary,
                size: 20,
              ),
              tooltip: 'Hapus dari favorit',
            ),
          ],
        ),
      ),
    );
  }

  Widget _fallbackThumb() => Container(
        width: 46,
        height: 46,
        color: AppColors.primarySurface,
        child: const Icon(
          Icons.restaurant_rounded,
          color: AppColors.primary,
          size: 22,
        ),
      );
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory({
    this.title = 'Tidak ada riwayat ditemukan',
    this.subtitle = 'Coba ubah kata kunci atau filter pencarian Anda.',
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              color: AppColors.primarySurface,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.history_rounded,
              size: 42,
              color: AppColors.primaryAccent,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    ),
  );
}

BoxDecoration _cardDecoration() => BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(16),
  boxShadow: [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.035),
      blurRadius: 12,
      offset: const Offset(0, 4),
    ),
  ],
);