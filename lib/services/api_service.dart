import '../models/data_item.dart';
import '../screens/financing_screen.dart';

typedef JsonMap = Map<String, dynamic>;

class BizMapApiService {
  static final Map<String, JsonMap> _districtStats = {
    'Алмазарский район': {
      'population': 398200,
      'ppIndex': 1.24,
      'activeBiz': 6120,
      'avgRent': 17.5,
      'growth': 13.8,
    },
    'Бектемирский район': {
      'population': 58400,
      'ppIndex': 1.18,
      'activeBiz': 1890,
      'avgRent': 14.2,
      'growth': 15.1,
    },
    'Мирабадский район': {
      'population': 149800,
      'ppIndex': 1.45,
      'activeBiz': 5310,
      'avgRent': 23.1,
      'growth': 15.7,
    },
    'Мирзо-Улугбекский район': {
      'population': 323100,
      'ppIndex': 1.34,
      'activeBiz': 6840,
      'avgRent': 21.5,
      'growth': 14.8,
    },
    'Сергелийский район': {
      'population': 164500,
      'ppIndex': 1.16,
      'activeBiz': 3450,
      'avgRent': 15.0,
      'growth': 16.4,
    },
    'Учтепинский район': {
      'population': 294800,
      'ppIndex': 1.21,
      'activeBiz': 5180,
      'avgRent': 16.8,
      'growth': 12.9,
    },
    'Чиланзарский район': {
      'population': 275100,
      'ppIndex': 1.15,
      'activeBiz': 5890,
      'avgRent': 16.2,
      'growth': 11.2,
    },
    'Шайхантахурский район': {
      'population': 360500,
      'ppIndex': 1.22,
      'activeBiz': 6320,
      'avgRent': 19.8,
      'growth': 13.5,
    },
    'Юнусабадский район': {
      'population': 366900,
      'ppIndex': 1.28,
      'activeBiz': 7410,
      'avgRent': 18.9,
      'growth': 12.4,
    },
    'Яккасарайский район': {
      'population': 134200,
      'ppIndex': 1.41,
      'activeBiz': 4920,
      'avgRent': 22.4,
      'growth': 16.1,
    },
    'Янгихаётский район': {
      'population': 162300,
      'ppIndex': 1.14,
      'activeBiz': 2410,
      'avgRent': 14.5,
      'growth': 17.8,
    },
    'Яшнабадский район': {
      'population': 296400,
      'ppIndex': 1.26,
      'activeBiz': 5640,
      'avgRent': 18.1,
      'growth': 14.6,
    },
  };

  static Future<List<BusinessLocation>> fetchLocations({
    String? city,
    String? district,
    String? category,
    int? maxBudget,
    int? maxPrice,
    double? targetArea,
  }) async {
    return mockLocations.where((loc) {
      if (city != null && city.isNotEmpty && loc.city != city) {
        return false;
      }
      if (district != null &&
          district.isNotEmpty &&
          district != 'Все районы' &&
          loc.district != district) {
        return false;
      }
      if (category != null &&
          category.isNotEmpty &&
          category != 'Все' &&
          category != 'Все категории' &&
          loc.category != category) {
        return false;
      }
      return true;
    }).toList();
  }

  static Future<JsonMap> fetchAnalyticsSummary({
    required String city,
    required String district,
    required String category,
    int? budget,
    double? area,
  }) async {
    final targetDistrict =
        district == 'Все районы' ? 'Мирзо-Улугбекский район' : district;
    final stat = _districtStats[targetDistrict] ??
        {
          'population': 285000,
          'ppIndex': 1.25,
          'activeBiz': 5400,
          'avgRent': 19.5,
          'growth': 13.2,
        };

    final double ppIndex = (stat['ppIndex'] as num).toDouble();
    final int population = stat['population'] as int;
    final int activeBiz = stat['activeBiz'] as int;
    final double avgRent = (stat['avgRent'] as num).toDouble();
    final double growth = (stat['growth'] as num).toDouble();

    final int overallMatchScore =
        (72 + (ppIndex - 1.0) * 42 + growth * 0.4).round().clamp(68, 97);
    final int paybackMonths = (18 / ppIndex).round().clamp(7, 24);
    final int competitorsNearby = (activeBiz / 1450).round().clamp(2, 15);

    return {
      'city': city,
      'district': targetDistrict,
      'category': category,
      'overallMatchScore': overallMatchScore,
      'purchasingPowerIndex': ppIndex,
      'population': population,
      'activeBusinesses': activeBiz,
      'competitorsNearby': competitorsNearby,
      'avgRentPerSqmUsd': avgRent,
      'demandGrowthPct': growth,
      'estimatedPaybackMonths': paybackMonths,
      'dataSources': ['data.egov.uz', 'siat.stat.uz', 'stat.uz'],
      'recommendation':
          'Район «$targetDistrict» демонстрирует рост спроса +$growth% и индекс покупательной способности ${ppIndex}x. Оптимальный формат для ниши «$category» — первая линия с прогнозируемой окупаемостью ~$paybackMonths мес.',
    };
  }

  static Future<List<FinancingProgram>> fetchFinancingPrograms({
    String? type,
  }) async {
    final allPrograms = [
      FinancingProgram.fromJson({
        'id': 'grant_pp306',
        'title': 'Грант до 300 млн сум',
        'provider': 'Центр содействия малому бизнесу (ПП-306)',
        'subtitle': 'на запуск точки, оборудование и цифровизацию',
        'category': 'Гранты',
        'max_amount': 'До 300 000 000 сум',
        'rate_or_term': 'Безвозмездно (целевой грант)',
        'description':
            'Государственный грант в рамках Комплексной программы непрерывной поддержки малого бизнеса.',
        'requirements': [
          'Регистрация ИП или ООО в РУз',
          'Наличие бизнес-плана и выбранной локации',
          'Прохождение обучения в Центре содействия малому бизнесу',
        ],
        'source_url': 'my.gov.uz / business.gov.uz',
      }),
      FinancingProgram.fromJson({
        'id': 'credit_brb_100',
        'title': 'Кредит без залога до 100 млн',
        'provider': 'Biznesni rivojlantirish banki (BRB)',
        'subtitle': 'программа «Bir Mahalla — Bir Biznes» до 7 лет',
        'category': 'Кредиты',
        'max_amount': 'До 100 млн без залога (до 300 млн с залогом)',
        'rate_or_term': '19%–21% годовых • до 84 мес.',
        'description':
            'Льготное финансирование для малого бизнеса на открытие торговых и сервисных точек в махаллях.',
        'requirements': [
          'Положительная кредитная история',
          'Целевое перечисление на оборудование или ремонт',
          'Залог 125% только при сумме свыше 100 млн сум',
        ],
        'source_url': 'brb.uz / bank.uz',
      }),
      FinancingProgram.fromJson({
        'id': 'support_edfond',
        'title': 'Компенсация ставки и залога',
        'provider': 'АО «Компания по развитию предпринимательства»',
        'subtitle': 'поручительство до 50% и покрытие процентов',
        'category': 'Программы поддержки',
        'max_amount': 'По кредитам до 5 млрд сум',
        'rate_or_term': 'Гарантия до 50% от суммы залога',
        'description':
            'Государственный фонд выступает поручителем перед банком и компенсирует часть процентных расходов.',
        'requirements': [
          'Субъект малого или среднего предпринимательства РУз',
          'Одобренная заявка в банке-партнёре',
          'Создание новых рабочих мест',
        ],
        'source_url': 'edfond.uz / data.egov.uz',
      }),
    ];

    if (type != null && type.isNotEmpty && type != 'Все') {
      return allPrograms.where((p) => p.category == type).toList();
    }
    return allPrograms;
  }

  static Future<void> submitLead({
    required String requestType,
    required String targetId,
    String userName = 'Gulferuz U.',
  }) async {
    await Future.delayed(const Duration(milliseconds: 250));
  }
}
