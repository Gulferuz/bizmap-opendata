import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ZoneRecommendation {
  final int rank;
  final String cellId;
  final String district;
  final double lat;
  final double lon;
  final double score;
  final double revenueMonth;
  final double profitBase;
  final double profitPess;
  final double profitOpt;
  final double? paybackBase;
  final double breakevenRevenue;
  final List<String> why;
  final String mainRisk;

  ZoneRecommendation({
    required this.rank,
    required this.cellId,
    required this.district,
    required this.lat,
    required this.lon,
    required this.score,
    required this.revenueMonth,
    required this.profitBase,
    required this.profitPess,
    required this.profitOpt,
    required this.paybackBase,
    required this.breakevenRevenue,
    required this.why,
    required this.mainRisk,
  });

  factory ZoneRecommendation.fromJson(Map<String, dynamic> json) {
    final unit = (json['unit_econ'] as Map<String, dynamic>?) ?? {};
    final prof = (unit['profit_month'] as Map<String, dynamic>?) ?? {};
    final payback = (unit['payback_months'] as Map<String, dynamic>?) ?? {};
    final whyList = (json['why'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        [];

    return ZoneRecommendation(
      rank: (json['rank'] as num?)?.toInt() ?? 1,
      cellId: json['cell_id']?.toString() ?? '',
      district: json['district']?.toString() ?? 'Ташкент',
      lat: (json['lat'] as num?)?.toDouble() ?? 41.3111,
      lon: (json['lon'] as num?)?.toDouble() ?? 69.2797,
      score: (json['score'] as num?)?.toDouble() ?? 0.0,
      revenueMonth: (unit['revenue_month'] as num?)?.toDouble() ?? 0.0,
      profitBase: (prof['base'] as num?)?.toDouble() ?? 0.0,
      profitPess: (prof['pess'] as num?)?.toDouble() ?? 0.0,
      profitOpt: (prof['opt'] as num?)?.toDouble() ?? 0.0,
      paybackBase: (payback['base'] as num?)?.toDouble(),
      breakevenRevenue: (unit['breakeven_revenue'] as num?)?.toDouble() ?? 0.0,
      why: whyList,
      mainRisk: json['main_risk']?.toString() ?? '',
    );
  }
}

class BizMapController extends ChangeNotifier {
  BizMapController._();
  static final BizMapController instance = BizMapController._();

  static const String baseUrl =
      'https://von-delight-realm-words.trycloudflare.com';

  // --- Этап 2: Параметры бизнеса ---
  String category = 'pharmacy';
  double avgCheck = 65000;
  double areaM2 = 60;
  double rentMonth = 12000000;
  double fotMonth = 18000000;
  double otherFixedMonth = 3000000;
  double varShare = 0.65;
  double investment = 150000000;

  // Параметры мощности по категориям
  int seats = 30; // food
  double turnsPerDay = 3.0; // food
  double checksPerM2Day = 1.8; // shops
  int tills = 2; // pharmacy
  int checksPerTillDay = 110; // pharmacy
  int chairs = 4; // beauty
  int hoursPerDay = 10; // beauty
  double utilization = 0.65; // beauty
  int rooms = 3; // clinics
  int visitsPerRoomDay = 12; // clinics
  int groups = 6; // education
  int groupSize = 10; // education

  // Существующие точки (расширение сети)
  List<List<double>> existingPoints = [];

  // --- Этап 3: Параметры финансирования ---
  double ownCapital = 40000000;
  int? desiredTermMonths = 36;
  int businessAgeMonths = 6;
  bool hasCollateral = true;
  bool hasOverdueDebts = false;
  bool usedMicroloanBefore = false;
  bool needZeroPercent = false;

  bool isLoading = false;
  String? errorMessage;
  List<ZoneRecommendation> zones = [];
  ZoneRecommendation? selectedZone;

  void selectZone(ZoneRecommendation z) {
    selectedZone = z;
    notifyListeners();
  }

  void updateStage3({
    double? newOwnCapital,
    int? newDesiredTermMonths,
    bool clearTerm = false,
    int? newBusinessAgeMonths,
    bool? newHasCollateral,
    bool? newHasOverdueDebts,
    bool? newUsedMicroloanBefore,
    bool? newNeedZeroPercent,
  }) {
    if (newOwnCapital != null) ownCapital = newOwnCapital;
    if (clearTerm) {
      desiredTermMonths = null;
    } else if (newDesiredTermMonths != null) {
      desiredTermMonths = newDesiredTermMonths;
    }
    if (newBusinessAgeMonths != null) businessAgeMonths = newBusinessAgeMonths;
    if (newHasCollateral != null) hasCollateral = newHasCollateral;
    if (newHasOverdueDebts != null) hasOverdueDebts = newHasOverdueDebts;
    if (newUsedMicroloanBefore != null) {
      usedMicroloanBefore = newUsedMicroloanBefore;
    }
    if (newNeedZeroPercent != null) needZeroPercent = newNeedZeroPercent;
    notifyListeners();
  }

  Map<String, dynamic> _buildCategoryCapacityPayload() {
    switch (category) {
      case 'food':
        return {
          'seats': seats,
          'turns_per_day': turnsPerDay,
        };
      case 'shops':
        return {
          'checks_per_m2_day': checksPerM2Day,
        };
      case 'pharmacy':
        return {
          'tills': tills,
          'checks_per_till_day': checksPerTillDay,
        };
      case 'beauty':
        return {
          'chairs': chairs,
          'hours_per_day': hoursPerDay,
          'utilization': utilization,
        };
      case 'clinics':
        return {
          'rooms': rooms,
          'visits_per_room_day': visitsPerRoomDay,
        };
      case 'education':
        return {
          'groups': groups,
          'group_size': groupSize,
        };
      default:
        return {};
    }
  }

  Future<void> fetchRecommendations({
    String? newCategory,
    double? newAvgCheck,
    double? newAreaM2,
    double? newRentMonth,
    double? newFotMonth,
    double? newOtherFixedMonth,
    double? newVarShare,
    double? newInvestment,
    int? newSeats,
    double? newTurnsPerDay,
    double? newChecksPerM2Day,
    int? newTills,
    int? newChecksPerTillDay,
    int? newChairs,
    int? newHoursPerDay,
    double? newUtilization,
    int? newRooms,
    int? newVisitsPerRoomDay,
    int? newGroups,
    int? newGroupSize,
    List<List<double>>? newExistingPoints,
  }) async {
    if (newCategory != null) category = newCategory;
    if (newAvgCheck != null) avgCheck = newAvgCheck;
    if (newAreaM2 != null) areaM2 = newAreaM2;
    if (newRentMonth != null) rentMonth = newRentMonth;
    if (newFotMonth != null) fotMonth = newFotMonth;
    if (newOtherFixedMonth != null) otherFixedMonth = newOtherFixedMonth;
    if (newVarShare != null) varShare = newVarShare;
    if (newInvestment != null) investment = newInvestment;

    if (newSeats != null) seats = newSeats;
    if (newTurnsPerDay != null) turnsPerDay = newTurnsPerDay;
    if (newChecksPerM2Day != null) checksPerM2Day = newChecksPerM2Day;
    if (newTills != null) tills = newTills;
    if (newChecksPerTillDay != null) checksPerTillDay = newChecksPerTillDay;
    if (newChairs != null) chairs = newChairs;
    if (newHoursPerDay != null) hoursPerDay = newHoursPerDay;
    if (newUtilization != null) utilization = newUtilization;
    if (newRooms != null) rooms = newRooms;
    if (newVisitsPerRoomDay != null) visitsPerRoomDay = newVisitsPerRoomDay;
    if (newGroups != null) groups = newGroups;
    if (newGroupSize != null) groupSize = newGroupSize;
    if (newExistingPoints != null) existingPoints = newExistingPoints;

    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final payload = <String, dynamic>{
        'category': category,
        'avg_check': avgCheck,
        'area_m2': areaM2,
        'rent_month': rentMonth,
        'fot_month': fotMonth,
        'other_fixed_month': otherFixedMonth,
        'var_share': varShare,
        'investment': investment,
        ..._buildCategoryCapacityPayload(),
        if (existingPoints.isNotEmpty) 'existing_points': existingPoints,
      };

      final response = await http
          .post(
            Uri.parse('$baseUrl/api/recommend'),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        final list = (data['recommendations'] as List<dynamic>? ?? [])
            .map((e) => ZoneRecommendation.fromJson(e as Map<String, dynamic>))
            .toList();

        zones = list;
        if (zones.isNotEmpty) {
          if (selectedZone == null ||
              !zones.any((z) => z.cellId == selectedZone!.cellId)) {
            selectedZone = zones.first;
          } else {
            selectedZone =
                zones.firstWhere((z) => z.cellId == selectedZone!.cellId);
          }
        }
      } else {
        errorMessage = 'Ошибка сервера (${response.statusCode})';
      }
    } catch (e) {
      errorMessage = 'Нет связи с сервером аналитики';
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }
}