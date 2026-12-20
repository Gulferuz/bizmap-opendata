import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;
import '../core/app_colors.dart';
import '../data/programs_data.dart';
import '../services/api_service.dart';
import '../services/bizmap_state.dart';

class FinancingProgram {
  final String id;
  final String title;
  final String provider;
  final String subtitle;
  final String category;
  final String maxAmount;
  final String rateOrTerm;
  final String description;
  final List<String> requirements;
  final String sourceUrl;
  final String portalUrl;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final bool isEligible;
  final String? ineligibleReason;

  const FinancingProgram({
    required this.id,
    required this.title,
    required this.provider,
    required this.subtitle,
    required this.category,
    required this.maxAmount,
    required this.rateOrTerm,
    required this.description,
    required this.requirements,
    required this.sourceUrl,
    this.portalUrl = 'https://my.gov.uz',
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    this.isEligible = true,
    this.ineligibleReason,
  });

  factory FinancingProgram.fromSupportProgram(SupportProgram p) {
    final ctrl = BizMapController.instance;
    final neededLoan =
        (ctrl.investment - ctrl.ownCapital).clamp(5000000.0, ctrl.investment);
    final baseProfit = ctrl.selectedZone?.profitBase ?? 25000000;
    final effRate = (p.annualRate - p.compensationDelta).clamp(0, 100);

    final effectiveTerm = ctrl.desiredTermMonths != null
        ? ctrl.desiredTermMonths!.clamp(6, p.maxTermMonths)
        : p.maxTermMonths;

    final payment = p.type == 'grant'
        ? 0.0
        : p.monthlyPayment(
            neededLoan,
            months: effectiveTerm,
            rateReduction: p.compensationDelta,
          );

    final coverage =
        payment > 0 ? (baseProfit / payment).toStringAsFixed(2) : '∞';
    final payMln = (payment / 1000000).toStringAsFixed(1);
    final neededMln = (neededLoan / 1000000).toStringAsFixed(0);
    final maxMln = (p.maxAmount / 1000000).toStringAsFixed(0);

    String? reason;
    if (ctrl.hasOverdueDebts) {
      reason = 'Есть просрочки по кредитам или налогам';
    } else if (ctrl.needZeroPercent && effRate > 0) {
      reason = 'Ставка ${effRate.toStringAsFixed(1)}% (запрошено 0%)';
    } else if (p.type == 'microloan' && ctrl.usedMicroloanBefore) {
      reason = 'Микрокредит по программе уже использовался ранее';
    } else if ((p.type == 'loan' || p.type == 'islamic') &&
        !ctrl.hasCollateral &&
        neededLoan > 100000000) {
      reason = 'Для суммы >100 млн сум требуется залог';
    } else if (p.type == 'grant' && ctrl.businessAgeMonths > 12) {
      reason = 'Грант ориентирован на новые проекты (до 12 мес.)';
    }

    String cat;
    IconData ic;
    Color bg;
    Color fg;

    if (p.type == 'grant') {
      cat = 'Гранты';
      ic = Icons.card_giftcard_rounded;
      bg = const Color(0xFFEEF2FF);
      fg = AppColors.primary;
    } else if (p.type == 'microloan' || p.type == 'loan' || p.type == 'islamic') {
      cat = 'Кредиты';
      ic = Icons.account_balance_rounded;
      bg = const Color(0xFFDCFCE7);
      fg = const Color(0xFF15803D);
    } else {
      cat = 'Программы поддержки';
      ic = Icons.verified_user_rounded;
      bg = const Color(0xFFFEF3C7);
      fg = const Color(0xFFD97706);
    }

    return FinancingProgram(
      id: p.id,
      title: p.name,
      provider: p.provider,
      subtitle: p.type == 'grant'
          ? 'Безвозвратное финансирование • до $maxMln млн'
          : 'Заём $neededMln млн → ~$payMln млн/мес (${coverage}x)',
      category: cat,
      maxAmount: 'До $maxMln млн сум',
      rateOrTerm: p.annualRate == 0
          ? '0% • безвозвратно'
          : '${effRate.toStringAsFixed(1)}% • $effectiveTerm мес.',
      description: p.benefitSummary,
      requirements: [
        p.eligibilityText,
        'Потребность в заёмных средствах (вложения − свои): $neededMln млн сум',
        if (p.type != 'grant')
          'Расчётный платёж на $effectiveTerm мес.: $payMln млн сум/мес (покрытие прибылью зоны: ${coverage}x)',
        'Актуализировано: ${p.verifiedDate}',
      ],
      sourceUrl: p.sourceUrl,
      portalUrl: p.portalUrl,
      icon: ic,
      iconBg: bg,
      iconColor: fg,
      isEligible: reason == null,
      ineligibleReason: reason,
    );
  }

  factory FinancingProgram.fromJson(Map<String, dynamic> json) {
    final category = json['category'] as String? ?? 'Программы поддержки';
    return FinancingProgram(
      id: json['id'].toString(),
      title: json['title'] as String? ?? '',
      provider: json['provider'] as String? ?? 'Господдержка РУз',
      subtitle: json['subtitle'] as String? ?? '',
      category: category,
      maxAmount: json['max_amount'] as String? ?? '',
      rateOrTerm: json['rate_or_term'] as String? ?? '',
      description: json['description'] as String? ?? '',
      requirements: (json['requirements'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      sourceUrl: json['source_url'] as String? ?? 'https://my.gov.uz',
      icon: category == 'Гранты'
          ? Icons.card_giftcard_rounded
          : category == 'Кредиты'
              ? Icons.account_balance_rounded
              : Icons.verified_user_rounded,
      iconBg: category == 'Гранты'
          ? const Color(0xFFEEF2FF)
          : category == 'Кредиты'
              ? const Color(0xFFDCFCE7)
              : const Color(0xFFFEF3C7),
      iconColor: category == 'Гранты'
          ? AppColors.primary
          : category == 'Кредиты'
              ? const Color(0xFF15803D)
              : const Color(0xFFD97706),
    );
  }
}

class FinancingScreen extends StatefulWidget {
  const FinancingScreen({super.key});

  @override
  State<FinancingScreen> createState() => _FinancingScreenState();
}

class _FinancingScreenState extends State<FinancingScreen> {
  String _selectedFilter = 'Все';

  final _ownCapitalController = TextEditingController(
    text: (BizMapController.instance.ownCapital / 1000000).toStringAsFixed(0),
  );
  final _termController = TextEditingController(
    text: BizMapController.instance.desiredTermMonths?.toString() ?? '36',
  );
  final _ageMonthsController = TextEditingController(
    text: BizMapController.instance.businessAgeMonths.toString(),
  );

  final List<String> _filters = const [
    'Все',
    'Гранты',
    'Кредиты',
    'Программы поддержки',
  ];

  @override
  void dispose() {
    _ownCapitalController.dispose();
    _termController.dispose();
    _ageMonthsController.dispose();
    super.dispose();
  }

  void _syncStage3Inputs() {
    final ctrl = BizMapController.instance;
    final ownMln = double.tryParse(_ownCapitalController.text.trim());
    final termRaw = _termController.text.trim();
    final ageRaw = int.tryParse(_ageMonthsController.text.trim());

    ctrl.updateStage3(
      newOwnCapital: ownMln != null ? ownMln * 1000000 : null,
      newDesiredTermMonths: termRaw.isEmpty ? null : int.tryParse(termRaw),
      clearTerm: termRaw.isEmpty,
      newBusinessAgeMonths: ageRaw,
    );
  }

  List<FinancingProgram> get _programs {
    final list = uzbekistanPrograms
        .map((p) => FinancingProgram.fromSupportProgram(p))
        .toList();
    list.sort((a, b) => (b.isEligible ? 1 : 0).compareTo(a.isEligible ? 1 : 0));
    return list;
  }

  List<FinancingProgram> get _filteredPrograms {
    if (_selectedFilter == 'Все') return _programs;
    return _programs.where((p) => p.category == _selectedFilter).toList();
  }

  void _showProgramDetails(FinancingProgram item) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 0),
        contentPadding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
        title: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: item.iconBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(item.icon, color: item.iconColor, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    item.provider,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!item.isEligible && item.ineligibleReason != null)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Text(
                    'Ограничение по анкете: ${item.ineligibleReason}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFB91C1C),
                    ),
                  ),
                ),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Лимит финансирования',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.maxAmount,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Условия и срок',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.rateOrTerm,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                item.description,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: AppColors.textSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Основные требования и расчёт:',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              ...item.requirements.map(
                (req) => Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.check_circle_rounded,
                        size: 16,
                        color: AppColors.success,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          req,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              InkWell(
                onTap: () => web.window.open(item.sourceUrl, '_blank'),
                child: Text(
                  'Первоисточник: ${item.sourceUrl}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.primary,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Закрыть'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              web.window.open(item.portalUrl, '_blank');
              try {
                await BizMapApiService.submitLead(
                  requestType: 'financing',
                  targetId: item.id,
                );
              } catch (_) {}
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Открыт портал подачи по программе «${item.title}»',
                    ),
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('Подать заявку'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 920;

    return ListenableBuilder(
      listenable: BizMapController.instance,
      builder: (context, _) {
        final ctrl = BizMapController.instance;
        final visiblePrograms = _filteredPrograms;
        final zone = ctrl.selectedZone;
        final invMln = (ctrl.investment / 1000000).toStringAsFixed(0);
        final profitMln =
            ((zone?.profitBase ?? 25000000) / 1000000).toStringAsFixed(1);

        return SingleChildScrollView(
          padding: EdgeInsets.all(isMobile ? 16 : 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Финансирование для бизнеса',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                zone != null
                    ? 'Зона: ${zone.district} • Вложения: $invMln млн сум • Базовая прибыль: $profitMln млн/мес'
                    : 'Актуальные программы господдержки, гранты и льготные кредиты Узбекистана',
                style: const TextStyle(
                  fontSize: 13.5,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Параметры заёмщика (для подбора условий)',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        SizedBox(
                          width: isMobile ? double.infinity : 210,
                          child: _stage3Input(
                            label: 'Собственные средства (млн)',
                            controller: _ownCapitalController,
                            hint: '40',
                          ),
                        ),
                        SizedBox(
                          width: isMobile ? double.infinity : 210,
                          child: _stage3Input(
                            label: 'Желаемый срок (мес., необяз.)',
                            controller: _termController,
                            hint: '36',
                          ),
                        ),
                        SizedBox(
                          width: isMobile ? double.infinity : 210,
                          child: _stage3Input(
                            label: 'Стаж бизнеса (мес.)',
                            controller: _ageMonthsController,
                            hint: '6',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilterChip(
                          label: const Text('Есть залог'),
                          selected: ctrl.hasCollateral,
                          onSelected: (v) =>
                              ctrl.updateStage3(newHasCollateral: v),
                          selectedColor: AppColors.primaryLight,
                          checkmarkColor: AppColors.primary,
                        ),
                        FilterChip(
                          label:
                              const Text('Есть просрочки по кредитам/налогам'),
                          selected: ctrl.hasOverdueDebts,
                          onSelected: (v) =>
                              ctrl.updateStage3(newHasOverdueDebts: v),
                          selectedColor: const Color(0xFFFEE2E2),
                          checkmarkColor: const Color(0xFFB91C1C),
                        ),
                        FilterChip(
                          label:
                              const Text('Уже брал микрокредит по программе'),
                          selected: ctrl.usedMicroloanBefore,
                          onSelected: (v) =>
                              ctrl.updateStage3(newUsedMicroloanBefore: v),
                          selectedColor: AppColors.primaryLight,
                          checkmarkColor: AppColors.primary,
                        ),
                        FilterChip(
                          label: const Text('Нужен вариант 0% (без процентов)'),
                          selected: ctrl.needZeroPercent,
                          onSelected: (v) =>
                              ctrl.updateStage3(newNeedZeroPercent: v),
                          selectedColor: AppColors.primaryLight,
                          checkmarkColor: AppColors.primary,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: _filters.map((f) {
                  final isSelected = _selectedFilter == f;
                  return ChoiceChip(
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isSelected) ...[
                          const Icon(
                            Icons.check_rounded,
                            size: 15,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 5),
                        ],
                        Text(f),
                      ],
                    ),
                    selected: isSelected,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _selectedFilter = f),
                    selectedColor: AppColors.primaryLight,
                    backgroundColor: Colors.white,
                    labelStyle: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.textSecondary,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: isSelected ? AppColors.primary : AppColors.border,
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final crossAxisCount = width < 620
                      ? 1
                      : width < 1050
                          ? 2
                          : 4;

                  final totalItems = visiblePrograms.length + 1;

                  return GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                      mainAxisExtent: 275,
                    ),
                    itemCount: totalItems,
                    itemBuilder: (context, index) {
                      if (index < visiblePrograms.length) {
                        return _buildProgramCard(visiblePrograms[index]);
                      }
                      return _buildPromoBannerCard();
                    },
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _stage3Input({
    required String label,
    required TextEditingController controller,
    required String hint,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 40,
          child: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            onChanged: (_) => _syncStage3Inputs(),
            style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
            decoration: InputDecoration(
              hintText: hint,
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide:
                    const BorderSide(color: AppColors.primary, width: 1.5),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProgramCard(FinancingProgram item) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: item.isEligible ? AppColors.border : const Color(0xFFFECACA),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: item.iconBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(item.icon, color: item.iconColor, size: 21),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: item.isEligible
                          ? const Color(0xFFDCFCE7)
                          : const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      item.isEligible ? 'Подходит' : 'Есть условие',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: item.isEligible
                            ? const Color(0xFF15803D)
                            : const Color(0xFFB91C1C),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                item.title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                item.provider,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                item.ineligibleReason ?? item.subtitle,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: item.isEligible
                      ? AppColors.textSecondary
                      : const Color(0xFFB91C1C),
                  height: 1.35,
                ),
              ),
            ],
          ),
          SizedBox(
            width: double.infinity,
            height: 36,
            child: TextButton(
              onPressed: () => _showProgramDetails(item),
              style: TextButton.styleFrom(
                backgroundColor: AppColors.primaryLight,
                foregroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'Подробнее →',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPromoBannerCard() {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFEEF2FF),
            Color(0xFFE0E7FF),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFD6E0FF)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              width: 175,
              child: ShaderMask(
                shaderCallback: (rect) {
                  return const LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Colors.transparent,
                      Colors.black87,
                      Colors.black,
                    ],
                    stops: [0.0, 0.38, 1.0],
                  ).createShader(rect);
                },
                blendMode: BlendMode.dstIn,
                child: Image.asset(
                  'assets/image/dashboard.jpg',
                  fit: BoxFit.cover,
                  alignment: Alignment.center,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 115, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'my.gov.uz / data.egov.uz',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Развивайте бизнес с поддержкой государства',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}