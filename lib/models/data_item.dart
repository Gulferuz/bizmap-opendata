class BusinessLocation {
  final String id;
  final String title;
  final String category;
  final String city;
  final String district;
  final String address;
  final String spaceType;
  final String rentTerm;
  final int priceUsd;
  final double areaSqm;
  final int matchScore; // Процент совместимости с бизнесом (0..100)
  final bool isVerified;
  final double mapX;
  final double mapY;
  final double lat;
  final double lng;

  const BusinessLocation({
    required this.id,
    required this.title,
    required this.category,
    required this.city,
    required this.district,
    required this.address,
    required this.spaceType,
    required this.rentTerm,
    required this.priceUsd,
    required this.areaSqm,
    required this.matchScore,
    this.isVerified = true,
    required this.mapX,
    required this.mapY,
    required this.lat,
    required this.lng,
  });
}

const List<BusinessLocation> mockLocations = [
  BusinessLocation(
    id: '1',
    title: 'Помещение на ул. Амира Темура',
    category: 'Кафе и рестораны',
    city: 'Ташкент',
    district: 'Мирзо-Улугбекский район',
    address: 'пр. Амира Темура, 45',
    spaceType: 'Торговое',
    rentTerm: 'Долгосрочная',
    priceUsd: 2500,
    areaSqm: 120,
    matchScore: 94,
    isVerified: true,
    mapX: 0.45,
    mapY: 0.32,
    lat: 41.3264,
    lng: 69.2867,
  ),
  BusinessLocation(
    id: '2',
    title: 'Офис в центре города',
    category: 'Магазины',
    city: 'Ташкент',
    district: 'Шайхантахурский район',
    address: 'ул. Навои, 18',
    spaceType: 'Офисное',
    rentTerm: 'Долгосрочная',
    priceUsd: 1800,
    areaSqm: 85,
    matchScore: 88,
    isVerified: true,
    mapX: 0.32,
    mapY: 0.45,
    lat: 41.3168,
    lng: 69.2484,
  ),
  BusinessLocation(
    id: '3',
    title: 'Торговая площадь в ТРЦ',
    category: 'Аптеки',
    city: 'Ташкент',
    district: 'Яккасарайский район',
    address: 'ул. Шота Руставели, 22',
    spaceType: 'Торговое',
    rentTerm: 'Долгосрочная',
    priceUsd: 3200,
    areaSqm: 150,
    matchScore: 91,
    isVerified: true,
    mapX: 0.58,
    mapY: 0.58,
    lat: 41.2946,
    lng: 69.2615,
  ),
  BusinessLocation(
    id: '4',
    title: 'Стрит-ритейл у метро Чиланзар',
    category: 'Салоны красоты',
    city: 'Ташкент',
    district: 'Чиланзарский район',
    address: 'ул. Бунёдкор, 52',
    spaceType: 'Торговое',
    rentTerm: 'Краткосрочная',
    priceUsd: 1400,
    areaSqm: 65,
    matchScore: 79,
    isVerified: false,
    mapX: 0.25,
    mapY: 0.68,
    lat: 41.2749,
    lng: 69.2043,
  ),
  BusinessLocation(
    id: '5',
    title: 'Помещение под клинику (Юнусабад)',
    category: 'Медицина',
    city: 'Ташкент',
    district: 'Юнусабадский район',
    address: 'ул. Ахмада Дониша, 14',
    spaceType: 'Офисное',
    rentTerm: 'Долгосрочная',
    priceUsd: 2900,
    areaSqm: 175,
    matchScore: 86,
    isVerified: true,
    mapX: 0.52,
    mapY: 0.22,
    lat: 41.3645,
    lng: 69.2881,
  ),
  BusinessLocation(
    id: '6',
    title: 'Учебный центр на Айбека',
    category: 'Образование',
    city: 'Ташкент',
    district: 'Мирабадский район',
    address: 'ул. Айбека, 30',
    spaceType: 'Офисное',
    rentTerm: 'Долгосрочная',
    priceUsd: 2100,
    areaSqm: 140,
    matchScore: 73,
    isVerified: true,
    mapX: 0.64,
    mapY: 0.44,
    lat: 41.2975,
    lng: 69.2772,
  ),
];