import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../services/api_service.dart';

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
  final IconData icon;
  final Color iconBg;
  final Color iconColor;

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
    required this.icon,
    required this.iconBg,
    required this.iconColor,
  });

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
      sourceUrl: json['source_url'] as String? ?? 'my.gov.uz',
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

  final List<String> _filters = const [
    'Все',
    'Гранты',
    'Кредиты',
    'Программы поддержки',
  ];

  static const List<FinancingProgram> _fallbackPrograms = [
    FinancingProgram(
      id: 'grant_pp306',
      title: 'Грант до 300 млн сум',
      provider: 'Центр содействия малому бизнесу (ПП-306)',
      subtitle: 'на запуск точки, оборудование и цифровизацию',
      category: 'Гранты',
      maxAmount: 'До 300 000 000 сум',
      rateOrTerm: 'Безвозмездно (целевой грант)',
      description:
          'Государственный грант в рамках Комплексной программы непрерывной поддержки малого бизнеса. Средства выделяются на покупку оборудования, внедрение IT-решений и запуск новых сервисных точек.',
      requirements: [
        'Регистрация в качестве ИП или ООО в Узбекистане',
        'Наличие бизнес-плана и выбранной локации',
        'Прохождение обучения в Центре содействия малому бизнесу',
      ],
      sourceUrl: 'my.gov.uz / business.gov.uz',
      icon: Icons.card_giftcard_rounded,
      iconBg: Color(0xFFEEF2FF),
      iconColor: AppColors.primary,
    ),
    FinancingProgram(
      id: 'credit_brb_100',
      title: 'Кредит без залога до 100 млн',
      provider: 'Biznesni rivojlantirish banki (BRB)',
      subtitle: 'программа «Bir Mahalla — Bir Biznes» до 7 лет',
      category: 'Кредиты',
      maxAmount: 'До 100 млн без залога (до 300 млн с залогом)',
      rateOrTerm: '19%–21% годовых • до 84 мес.',
      description:
          'Льготное финансирование для малого бизнеса и самозанятых на открытие торговых и сервисных точек в махаллях. До 100 млн сумов выдаётся без залогового обеспечения.',
      requirements: [
        'Положительная кредитная история',
        'Целевое перечисление на оборудование или ремонт точки',
        'Залог 125% требуется только при сумме свыше 100 млн сум',
      ],
      sourceUrl: 'brb.uz / bank.uz',
      icon: Icons.account_balance_rounded,
      iconBg: Color(0xFFDCFCE7),
      iconColor: Color(0xFF15803D),
    ),
    FinancingProgram(
      id: 'support_edfond',
      title: 'Компенсация ставки и залога',
      provider: 'АО «Компания по развитию предпринимательства»',
      subtitle: 'поручительство до 50% и покрытие процентов',
      category: 'Программы поддержки',
      maxAmount: 'По кредитам до 5 млрд сум',
      rateOrTerm: 'Гарантия до 50% от суммы залога',
      description:
          'Государственный фонд выступает поручителем перед коммерческим банком, если у предпринимателя не хватает собственного залога, а также компенсирует часть процентных расходов.',
      requirements: [
        'Субъект малого или среднего предпринимательства РУз',
        'Одобренная заявка в одном из банков-партнёров',
        'Создание новых рабочих мест по проекту',
      ],
      sourceUrl: 'edfond.uz / data.egov.uz',
      icon: Icons.verified_user_rounded,
      iconBg: Color(0xFFFEF3C7),
      iconColor: Color(0xFFD97706),
    ),
  ];

  List<FinancingProgram> _programs = _fallbackPrograms;

  @override
  void initState() {
    super.initState();
    _loadPrograms();
  }

  Future<void> _loadPrograms() async {
    try {
      final data = await BizMapApiService.fetchFinancingPrograms();
      if (mounted && data.isNotEmpty) {
        setState(() => _programs = data);
      }
    } catch (_) {}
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
                'Основные требования:',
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
              Text(
                'Источник данных: ${item.sourceUrl}',
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textMuted,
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
              await BizMapApiService.submitLead(
                requestType: 'financing',
                targetId: item.id,
              );
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Заявка по программе «${item.title}» сохранена в БД',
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
    final visiblePrograms = _filteredPrograms;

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
          const Text(
            'Актуальные программы господдержки, гранты и льготные кредиты Узбекистана',
            style: TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 20),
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
                  color:
                      isSelected ? AppColors.primary : AppColors.textSecondary,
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
          const SizedBox(height: 24),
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
                  mainAxisExtent: 255,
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
  }

  Widget _buildProgramCard(FinancingProgram item) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: item.iconBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(item.icon, color: item.iconColor, size: 24),
              ),
              const SizedBox(height: 14),
              Text(
                item.title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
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
                item.subtitle,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                  height: 1.35,
                ),
              ),
            ],
          ),
          SizedBox(
            width: double.infinity,
            height: 38,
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