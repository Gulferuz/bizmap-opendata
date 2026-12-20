import 'dart:math';

class SupportProgram {
  final String id;
  final String name;
  final String provider;
  final String type;
  final double minAmount;
  final double maxAmount;
  final double annualRate;
  final double compensationDelta;
  final int maxTermMonths;
  final bool requiresCollateral;
  final bool isIslamic;
  final bool requiresCleanCredit;
  final bool requiresRepeatProgram;
  final List<String> allowedCategories;
  final String benefitSummary;
  final String eligibilityText;
  final String verifiedDate;
  final String sourceUrl;
  final String portalUrl;

  const SupportProgram({
    required this.id,
    required this.name,
    required this.provider,
    required this.type,
    required this.minAmount,
    required this.maxAmount,
    required this.annualRate,
    this.compensationDelta = 0,
    required this.maxTermMonths,
    required this.requiresCollateral,
    this.isIslamic = false,
    this.requiresCleanCredit = true,
    this.requiresRepeatProgram = false,
    required this.allowedCategories,
    required this.benefitSummary,
    required this.eligibilityText,
    required this.verifiedDate,
    required this.sourceUrl,
    required this.portalUrl,
  });

  double monthlyPayment(double principal, {int? months, double rateReduction = 0}) {
    final n = months ?? maxTermMonths;
    if (principal <= 0 || n <= 0) return 0;
    final effectiveAnnual = max(0.0, annualRate - rateReduction);
    if (effectiveAnnual == 0) return principal / n;
    final r = (effectiveAnnual / 100.0) / 12.0;
    return principal * r / (1 - pow(1 + r, -n));
  }
}

const List<SupportProgram> uzbekistanPrograms = [
  SupportProgram(
    id: 'pp204_base',
    name: 'Непрерывная поддержка малого бизнеса (базовый)',
    provider: 'Банк развития бизнеса (brb.uz)',
    type: 'microloan',
    minAmount: 10000000,
    maxAmount: 300000000,
    annualRate: 21.0,
    maxTermMonths: 84,
    requiresCollateral: false,
    allowedCategories: ['food', 'shops', 'pharmacy', 'beauty', 'clinics', 'education'],
    benefitSummary: 'До 100 млн сумов без залога, общий лимит до 300 млн, льготный период до 24 мес.',
    eligibilityText: 'ИП/ООО, отсутствие просрочек и налоговых долгов.',
    verifiedDate: '20.12.2026',
    sourceUrl: 'https://lex.uz/ru/docs/8238385',
    portalUrl: 'https://my.gov.uz/ru/page/get-credit-history',
  ),
  SupportProgram(
    id: 'pp204_repeat',
    name: 'Микрокредит без залога до 200 млн (повторный)',
    provider: 'Банк развития бизнеса (brb.uz)',
    type: 'microloan',
    minAmount: 10000000,
    maxAmount: 300000000,
    annualRate: 21.0,
    maxTermMonths: 84,
    requiresCollateral: false,
    requiresRepeatProgram: true,
    allowedCategories: ['food', 'shops', 'pharmacy', 'beauty', 'clinics', 'education'],
    benefitSummary: 'С 01.07.2026 беззалоговый порог повышен до 200 млн сумов при повторном обращении.',
    eligibilityText: 'Положительная история по предыдущему микрокредиту в рамках программы.',
    verifiedDate: '20.12.2026',
    sourceUrl: 'https://lex.uz/ru/docs/8238385',
    portalUrl: 'https://my.gov.uz/ru/page/get-credit-history',
  ),
  SupportProgram(
    id: 'tenge_online',
    name: 'Онлайн-кредит для ИП',
    provider: 'Tenge Bank (tengebank.uz)',
    type: 'loan',
    minAmount: 10000000,
    maxAmount: 500000000,
    annualRate: 24.9,
    maxTermMonths: 36,
    requiresCollateral: false,
    allowedCategories: ['food', 'shops', 'pharmacy', 'beauty', 'education'],
    benefitSummary: 'Ставка от 24,9% годовых, быстрое онлайн-оформление на оборотку и товарный запас.',
    eligibilityText: 'Действующий ИП от 6 месяцев с оборотами по расчётному счёту.',
    verifiedDate: '20.12.2026',
    sourceUrl: 'https://www.spot.uz/ru/2026/11/13/tenge-bank/',
    portalUrl: 'https://tengebank.uz',
  ),
  SupportProgram(
    id: 'edcom_comp',
    name: 'Компенсация процентной ставки (до 5 млрд)',
    provider: 'АО «Компания по развитию предпринимательства»',
    type: 'compensation',
    minAmount: 50000000,
    maxAmount: 5000000000,
    annualRate: 24.9,
    compensationDelta: 6.0,
    maxTermMonths: 60,
    requiresCollateral: true,
    allowedCategories: ['food', 'beauty', 'clinics', 'education'],
    benefitSummary: 'Снижает эффективную ставку кредита/лизинга на часть суммы до 5 млрд сумов.',
    eligibilityText: 'Отсутствие налоговых долгов; не распространяется на чистую торговлю и подакцизные товары.',
    verifiedDate: '20.12.2026',
    sourceUrl: 'https://lex.uz/ru/docs/8238385',
    portalUrl: 'https://my.gov.uz',
  ),
  SupportProgram(
    id: 'pkm598_guarantee',
    name: 'Контргарантия по кредитам до 10 млрд (75% залога)',
    provider: 'АО «Компания по развитию предпринимательства»',
    type: 'guarantee',
    minAmount: 100000000,
    maxAmount: 10000000000,
    annualRate: 23.0,
    maxTermMonths: 60,
    requiresCollateral: false,
    allowedCategories: ['food', 'clinics', 'education', 'beauty'],
    benefitSummary: 'Покрывает до 75% залогового обеспечения — предпринимателю достаточно 25% собственного залога.',
    eligibilityText: 'Без просрочек по кредитам и налогам; исключена чистая торговля.',
    verifiedDate: '20.12.2026',
    sourceUrl: 'https://lex.uz/docs/-8563658',
    portalUrl: 'https://anhor.uz/ru/novosti/uzbekistan-sistema-podderzhki-biznesa',
  ),
  SupportProgram(
    id: 'leasing_equip',
    name: 'Лизинг коммерческого оборудования',
    provider: 'Uzbek Leasing / Hamkorbank',
    type: 'leasing',
    minAmount: 50000000,
    maxAmount: 5000000000,
    annualRate: 24.0,
    maxTermMonths: 36,
    requiresCollateral: false,
    allowedCategories: ['food', 'beauty', 'clinics'],
    benefitSummary: 'Аванс 20–30%, залогом выступает само приобретаемое оборудование (кухня, клиника, салон).',
    eligibilityText: 'ИП или ООО от 6 месяцев работы.',
    verifiedDate: '20.12.2026',
    sourceUrl: 'https://uzbekleasing.uz',
    portalUrl: 'https://uzbekleasing.uz',
  ),
  SupportProgram(
    id: 'openbank_islamic',
    name: 'Исламское финансирование: Мурабаха / Иджара',
    provider: 'Open Bank (первая лицензия ЦБ РУз от 23.10.2026)',
    type: 'islamic',
    minAmount: 20000000,
    maxAmount: 1000000000,
    annualRate: 20.0,
    maxTermMonths: 24,
    requiresCollateral: false,
    isIslamic: true,
    allowedCategories: ['food', 'shops', 'pharmacy', 'beauty', 'clinics', 'education'],
    benefitSummary: 'Без ссудного процента: фиксированная торговая наценка банка (ориентир расчёта, не оферта).',
    eligibilityText: 'Соответствие деятельности нормам шариата (без алкоголя и азартных игр).',
    verifiedDate: '20.12.2026',
    sourceUrl: 'https://uzdaily.uz/ru/tsb-uzbekistana-vydal-pervuiu-litsenziiu-na-islamskii-banking',
    portalUrl: 'https://openbank.uz',
  ),
  SupportProgram(
    id: 'pp204_grant',
    name: 'Грант до 300 млн на масштабирование (ТОП-100)',
    provider: 'АО «Компания по развитию предпринимательства»',
    type: 'grant',
    minAmount: 50000000,
    maxAmount: 300000000,
    annualRate: 0.0,
    maxTermMonths: 12,
    requiresCollateral: false,
    allowedCategories: ['food', 'shops', 'pharmacy', 'beauty', 'clinics', 'education'],
    benefitSummary: '0% (безвозвратный грант) для 100 расширяющихся предпринимателей ежегодно до мая.',
    eligibilityText: 'Конкурсный отбор: внедрение цифровизации, международных стандартов или «зелёных» технологий.',
    verifiedDate: '20.12.2026',
    sourceUrl: 'https://lex.uz/ru/docs/8238385',
    portalUrl: 'https://my.gov.uz',
  ),
];