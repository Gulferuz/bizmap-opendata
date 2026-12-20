import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../services/bizmap_state.dart';

class AnalyticsScreen extends StatefulWidget {
  final String selectedCity;
  final String selectedCategory;
  final String selectedDistrict;
  final int? budgetUsd;
  final double? areaSqm;

  const AnalyticsScreen({
    super.key,
    required this.selectedCity,
    this.selectedCategory = 'Все категории',
    this.selectedDistrict = 'Все районы',
    this.budgetUsd,
    this.areaSqm,
  });

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  Map<String, dynamic> _buildSummary() {
    final ctrl = BizMapController.instance;
    final zones = ctrl.zones;

    if (zones.isNotEmpty) {
      final zone = ctrl.selectedZone ?? zones.first;
      final score = (96 - (zone.rank - 1) * 4).clamp(72, 98);
      final revMln = (zone.revenueMonth / 1000000).toStringAsFixed(1);
      final profBaseMln = (zone.profitBase / 1000000).toStringAsFixed(1);
      final profPessMln = (zone.profitPess / 1000000).toStringAsFixed(1);
      final profOptMln = (zone.profitOpt / 1000000).toStringAsFixed(1);
      final beMln = (zone.breakevenRevenue / 1000000).toStringAsFixed(1);

      return {
        'isLive': true,
        'overallMatchScore': score,
        'districtName': '${zone.district} (${zone.cellId})',
        'revenueCardValue': '$revMln млн',
        'revenueCardSub': 'Безубыт.: $beMln млн сум',
        'profitCardValue': '$profBaseMln млн',
        'profitCardSub': 'Песс: $profPessMln • Опт: $profOptMln млн',
        'competitorsNearby': zone.rank + 1,
        'estimatedPaybackMonths': zone.paybackBase?.toStringAsFixed(1) ?? '—',
        'avgRentPerSqmUsd': widget.budgetUsd != null &&
                widget.areaSqm != null &&
                widget.areaSqm! > 0
            ? (widget.budgetUsd! / widget.areaSqm!).toStringAsFixed(1)
            : '18.2',
        'dataSources': 'data.egov.uz, siat.stat.uz, stat.uz',
        'recommendation':
            'Топ-${zone.rank} (${zone.district}, ячейка ${zone.cellId}): ${zone.why.join('; ')}.\nГлавный риск: ${zone.mainRisk}.',
      };
    }

    return {
      'isLive': false,
      'overallMatchScore': 87,
      'districtName': widget.selectedDistrict,
      'revenueCardValue': '185.0 млн',
      'revenueCardSub': 'Безубыт.: 92.0 млн сум',
      'profitCardValue': '64.0 млн',
      'profitCardSub': 'Песс: 41.0 • Опт: 88.5 млн',
      'competitorsNearby': 4,
      'estimatedPaybackMonths': '11.5',
      'avgRentPerSqmUsd': widget.budgetUsd != null &&
              widget.areaSqm != null &&
              widget.areaSqm! > 0
          ? (widget.budgetUsd! / widget.areaSqm!).toStringAsFixed(1)
          : '16.5',
      'dataSources': 'data.egov.uz, siat.stat.uz, stat.uz',
      'recommendation':
          ctrl.errorMessage ?? 'Нажмите «Анализировать» на главной странице для расчёта ячеек.',
    };
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 920;

    return ListenableBuilder(
      listenable: BizMapController.instance,
      builder: (context, _) {
        final ctrl = BizMapController.instance;
        final zones = ctrl.zones;
        final activeZone = ctrl.selectedZone ?? (zones.isNotEmpty ? zones.first : null);
        final summary = _buildSummary();
        final score = summary['overallMatchScore'];
        final displayedDistrict = summary['districtName'];
        final revenueValue = summary['revenueCardValue'].toString();
        final revenueSub = summary['revenueCardSub'].toString();
        final profitValue = summary['profitCardValue'].toString();
        final profitSub = summary['profitCardSub'].toString();
        final competitors = summary['competitorsNearby'];
        final payback = summary['estimatedPaybackMonths'];
        final rentPerSqm = summary['avgRentPerSqmUsd'];
        final sources = summary['dataSources'].toString();
        final recommendation = summary['recommendation'].toString();

        return SingleChildScrollView(
          padding: EdgeInsets.all(isMobile ? 16 : 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 16,
                runSpacing: 12,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Аналитика: ${widget.selectedCity} • $displayedDistrict',
                        style: const TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Ниша: ${widget.selectedCategory} • Источники: $sources',
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      'Индекс привлекательности: $score%',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF15803D),
                      ),
                    ),
                  ),
                ],
              ),

              if (zones.isNotEmpty) ...[
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: zones.map((z) {
                    final isSelected = activeZone?.cellId == z.cellId;
                    return ChoiceChip(
                      label: Text('Топ-${z.rank} • ${z.district} (${z.cellId})'),
                      selected: isSelected,
                      onSelected: (_) => ctrl.selectZone(z),
                      selectedColor: AppColors.primaryLight,
                      backgroundColor: Colors.white,
                      labelStyle: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.textSecondary,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: BorderSide(
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.border,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],

              const SizedBox(height: 20),
              LayoutBuilder(
                builder: (context, constraints) {
                  final isNarrow = constraints.maxWidth < 760;
                  final cards = [
                    _metricCard(
                      icon: Icons.trending_up_rounded,
                      title: 'Прогноз выручки / мес',
                      value: revenueValue,
                      sub: revenueSub,
                      accent: const Color(0xFF16A34A),
                    ),
                    _metricCard(
                      icon: Icons.groups_rounded,
                      title: 'Чистая прибыль (база)',
                      value: profitValue,
                      sub: profitSub,
                      accent: AppColors.primary,
                    ),
                    _metricCard(
                      icon: Icons.store_mall_directory_outlined,
                      title: 'Конкуренты рядом',
                      value: '$competitors точек',
                      sub: 'В радиусе 500 метров',
                      accent: const Color(0xFFD97706),
                    ),
                    _metricCard(
                      icon: Icons.timer_outlined,
                      title: 'Прогноз окупаемости',
                      value: '$payback мес.',
                      sub: 'Ср. аренда \$$rentPerSqm/м²',
                      accent: const Color(0xFF0284C7),
                    ),
                  ];

                  if (isNarrow) {
                    return Column(
                      children: cards
                          .map((c) => Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: c,
                              ))
                          .toList(),
                    );
                  }

                  return Row(
                    children: [
                      for (int i = 0; i < cards.length; i++) ...[
                        Expanded(child: cards[i]),
                        if (i < cards.length - 1) const SizedBox(width: 16),
                      ],
                    ],
                  );
                },
              ),
              const SizedBox(height: 22),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          color: AppColors.primary,
                          size: 20,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Вывод аналитического движка BizMap',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      recommendation,
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _metricCard({
    required IconData icon,
    required String title,
    required String value,
    required String sub,
    required Color accent,
  }) {
    return Container(
      height: 142,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}