import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../core/app_colors.dart';
import '../models/data_item.dart';
import '../services/bizmap_state.dart';
import 'analytics_screen.dart';
import 'auth_screen.dart';
import 'financing_screen.dart';
import 'map_screen.dart';

class HomeScreen extends StatefulWidget {
  final String userName;
  const HomeScreen({super.key, this.userName = 'Gulferuz U.'});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedNavIndex = 0;
  String _selectedCity = 'Ташкент';
  String _selectedBusinessCategory = 'Аптеки';
  bool _showAdvanced = false;
  bool _isAnalyzing = false;

  // Обязательные и базовые поля Этапа 2
  final _avgCheckController = TextEditingController(text: '65000');
  final _rentMonthController = TextEditingController(text: '12000000');
  final _fotMonthController = TextEditingController(text: '18000000');
  final _areaController = TextEditingController(text: '60');
  final _investmentController = TextEditingController(text: '150000000');

  // Дополнительные поля Этапа 2
  final _otherFixedController = TextEditingController(text: '3000000');
  final _varShareController = TextEditingController(text: '70');
  final _existingCoordsController = TextEditingController();

  // Динамические поля мощности по категориям
  final _capField1Controller = TextEditingController(text: '2');
  final _capField2Controller = TextEditingController(text: '110');
  final _capField3Controller = TextEditingController(text: '65');

  final MapController _mapController = MapController();
  String? _activePinId;
  List<BusinessLocation> _serverLocations = mockLocations;

  final List<String> _cities = ['Ташкент', 'Самарканд', 'Бухара', 'Нукус'];

  static const Map<String, LatLng> _cityCenters = {
    'Ташкент': LatLng(41.3111, 69.2650),
    'Самарканд': LatLng(39.6542, 66.9597),
    'Бухара': LatLng(39.7681, 64.4556),
    'Нукус': LatLng(42.4619, 59.6166),
  };

  final List<String> _businessCategories = const [
    'Кафе и рестораны',
    'Магазины',
    'Аптеки',
    'Салоны красоты',
    'Медицина',
    'Образование',
  ];

  static const Map<String, String> _categoryToApi = {
    'Кафе и рестораны': 'food',
    'Магазины': 'shops',
    'Аптеки': 'pharmacy',
    'Салоны красоты': 'beauty',
    'Медицина': 'clinics',
    'Образование': 'education',
  };

  @override
  void initState() {
    super.initState();
    _applyCategoryDefaults(_selectedBusinessCategory);
    _loadPreviewLocations();
  }

  @override
  void dispose() {
    _avgCheckController.dispose();
    _rentMonthController.dispose();
    _fotMonthController.dispose();
    _areaController.dispose();
    _investmentController.dispose();
    _otherFixedController.dispose();
    _varShareController.dispose();
    _existingCoordsController.dispose();
    _capField1Controller.dispose();
    _capField2Controller.dispose();
    _capField3Controller.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _applyCategoryDefaults(String category) {
    switch (category) {
      case 'Кафе и рестораны':
        _avgCheckController.text = '85000';
        _varShareController.text = '35';
        _capField1Controller.text = '30';
        _capField2Controller.text = '3.0';
        break;
      case 'Магазины':
        _avgCheckController.text = '55000';
        _varShareController.text = '70';
        _capField1Controller.text = '1.8';
        break;
      case 'Аптеки':
        _avgCheckController.text = '65000';
        _varShareController.text = '70';
        _capField1Controller.text = '2';
        _capField2Controller.text = '110';
        break;
      case 'Салоны красоты':
        _avgCheckController.text = '120000';
        _varShareController.text = '25';
        _capField1Controller.text = '4';
        _capField2Controller.text = '10';
        _capField3Controller.text = '65';
        break;
      case 'Медицина':
        _avgCheckController.text = '180000';
        _varShareController.text = '30';
        _capField1Controller.text = '3';
        _capField2Controller.text = '12';
        break;
      case 'Образование':
        _avgCheckController.text = '650000';
        _varShareController.text = '20';
        _capField1Controller.text = '6';
        _capField2Controller.text = '10';
        break;
    }
  }

  List<List<double>> _parseExistingPoints(String raw) {
    final result = <List<double>>[];
    for (final line in raw.split(';')) {
      final parts = line.trim().split(',');
      if (parts.length == 2) {
        final lat = double.tryParse(parts[0].trim());
        final lon = double.tryParse(parts[1].trim());
        if (lat != null && lon != null) {
          result.add([lat, lon]);
        }
      }
    }
    return result;
  }

  Future<void> _loadPreviewLocations() async {
    final apiCat = _categoryToApi[_selectedBusinessCategory] ?? 'pharmacy';
    final avgCheck = double.tryParse(_avgCheckController.text.trim()) ?? 65000;
    final rentMonth =
        double.tryParse(_rentMonthController.text.trim()) ?? 12000000;
    final fotMonth =
        double.tryParse(_fotMonthController.text.trim()) ?? 18000000;
    final area = double.tryParse(_areaController.text.trim()) ?? 60;
    final investment =
        double.tryParse(_investmentController.text.trim()) ?? 150000000;
    final otherFixed =
        double.tryParse(_otherFixedController.text.trim()) ?? 3000000;
    final varSharePct =
        double.tryParse(_varShareController.text.trim()) ?? 70;
    final varShare = (varSharePct > 1 ? varSharePct / 100.0 : varSharePct)
        .clamp(0.0, 0.95);
    final existingPoints =
        _parseExistingPoints(_existingCoordsController.text);

    final f1 = double.tryParse(_capField1Controller.text.trim());
    final f2 = double.tryParse(_capField2Controller.text.trim());
    final f3 = double.tryParse(_capField3Controller.text.trim());

    await BizMapController.instance.fetchRecommendations(
      newCategory: apiCat,
      newAvgCheck: avgCheck,
      newAreaM2: area,
      newRentMonth: rentMonth,
      newFotMonth: fotMonth,
      newOtherFixedMonth: otherFixed,
      newVarShare: varShare,
      newInvestment: investment,
      newSeats: apiCat == 'food' ? (f1?.toInt() ?? 30) : null,
      newTurnsPerDay: apiCat == 'food' ? (f2 ?? 3.0) : null,
      newChecksPerM2Day: apiCat == 'shops' ? (f1 ?? 1.8) : null,
      newTills: apiCat == 'pharmacy' ? (f1?.toInt() ?? 2) : null,
      newChecksPerTillDay: apiCat == 'pharmacy' ? (f2?.toInt() ?? 110) : null,
      newChairs: apiCat == 'beauty' ? (f1?.toInt() ?? 4) : null,
      newHoursPerDay: apiCat == 'beauty' ? (f2?.toInt() ?? 10) : null,
      newUtilization: apiCat == 'beauty'
          ? ((f3 != null && f3 > 1 ? f3 / 100.0 : (f3 ?? 0.65)))
          : null,
      newRooms: apiCat == 'clinics' ? (f1?.toInt() ?? 3) : null,
      newVisitsPerRoomDay: apiCat == 'clinics' ? (f2?.toInt() ?? 12) : null,
      newGroups: apiCat == 'education' ? (f1?.toInt() ?? 6) : null,
      newGroupSize: apiCat == 'education' ? (f2?.toInt() ?? 10) : null,
      newExistingPoints: existingPoints,
    );

    final apiZones = BizMapController.instance.zones;
    if (mounted && apiZones.isNotEmpty) {
      setState(() {
        _serverLocations = apiZones.map((z) {
          final score = (96 - (z.rank - 1) * 4).clamp(72, 98);
          return BusinessLocation(
            id: z.cellId,
            title: 'Топ-${z.rank} • ${z.district}',
            category: _selectedBusinessCategory,
            city: 'Ташкент',
            district: z.district,
            address: '${z.district} (${z.cellId})',
            spaceType: 'Стрит-ритейл (1 этаж)',
            rentTerm: z.why.isNotEmpty ? z.why.first : 'Высокий спрос',
            priceUsd: (rentMonth / 12800).round(),
            areaSqm: area,
            matchScore: score,
            isVerified: true,
            mapX: 0.5,
            mapY: 0.5,
            lat: z.lat,
            lng: z.lon,
          );
        }).toList();
      });
    }
  }

  List<BusinessLocation> get _visiblePins {
    return _serverLocations.where((loc) => loc.city == _selectedCity).toList();
  }

  Color _scoreColor(int score) {
    if (score >= 85) return const Color(0xFF16A34A);
    if (score >= 75) return AppColors.primary;
    return const Color(0xFFD97706);
  }

  void _goBackToAuth() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const AuthScreen()),
      );
    }
  }

  Future<void> _runAnalysis() async {
    if (_avgCheckController.text.trim().isEmpty ||
        _rentMonthController.text.trim().isEmpty ||
        _fotMonthController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Заполните обязательные поля: Средний чек, Аренда в месяц и ФОТ',
          ),
        ),
      );
      return;
    }

    setState(() => _isAnalyzing = true);
    await _loadPreviewLocations();
    if (mounted) {
      setState(() {
        _isAnalyzing = false;
        _selectedNavIndex = 1;
      });
    }
  }

  Widget _buildActiveBody(bool isMobile) {
    switch (_selectedNavIndex) {
      case 1:
        return AnalyticsScreen(
          selectedCity: _selectedCity,
          selectedCategory: _selectedBusinessCategory,
          budgetUsd: ((double.tryParse(_rentMonthController.text.trim()) ??
                      12000000) /
                  12800)
              .round(),
          areaSqm: double.tryParse(_areaController.text.trim()),
        );
      case 2:
        return const FinancingScreen();
      case 3:
        return _buildAboutSection(isMobile);
      default:
        return _buildMainAnalyzerBody(isMobile);
    }
  }

  Widget _buildMainAnalyzerBody(bool isMobile) {
    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 16 : 26),
      child: Container(
        padding: EdgeInsets.all(isMobile ? 18 : 26),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF1E293B).withValues(alpha: 0.04),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: isMobile
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildAnalyzerForm(),
                  const SizedBox(height: 20),
                  SizedBox(height: 360, child: _buildMapPreview()),
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 12, child: _buildAnalyzerForm()),
                  const SizedBox(width: 24),
                  Expanded(
                    flex: 11,
                    child: SizedBox(
                      height: _showAdvanced ? 540 : 425,
                      child: _buildMapPreview(),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildCategoryCapacityRow() {
    switch (_selectedBusinessCategory) {
      case 'Кафе и рестораны':
        return Row(
          children: [
            Expanded(
              child: _buildLabeledInput(
                label: 'Посадочных мест',
                controller: _capField1Controller,
                icon: Icons.chair_alt_rounded,
                hint: '30',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildLabeledInput(
                label: 'Оборотов места/день',
                controller: _capField2Controller,
                icon: Icons.sync_rounded,
                hint: '3.0',
              ),
            ),
          ],
        );
      case 'Магазины':
        return _buildLabeledInput(
          label: 'Чеков на 1 м² в день',
          controller: _capField1Controller,
          icon: Icons.receipt_long_rounded,
          hint: '1.8',
        );
      case 'Аптеки':
        return Row(
          children: [
            Expanded(
              child: _buildLabeledInput(
                label: 'Число касс',
                controller: _capField1Controller,
                icon: Icons.point_of_sale_rounded,
                hint: '2',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildLabeledInput(
                label: 'Чеков на кассу/день',
                controller: _capField2Controller,
                icon: Icons.receipt_rounded,
                hint: '110',
              ),
            ),
          ],
        );
      case 'Салоны красоты':
        return Row(
          children: [
            Expanded(
              child: _buildLabeledInput(
                label: 'Кресел',
                controller: _capField1Controller,
                icon: Icons.event_seat_rounded,
                hint: '4',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildLabeledInput(
                label: 'Часов/день',
                controller: _capField2Controller,
                icon: Icons.schedule_rounded,
                hint: '10',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildLabeledInput(
                label: 'Загрузка %',
                controller: _capField3Controller,
                icon: Icons.pie_chart_outline_rounded,
                hint: '65',
              ),
            ),
          ],
        );
      case 'Медицина':
        return Row(
          children: [
            Expanded(
              child: _buildLabeledInput(
                label: 'Кабинетов',
                controller: _capField1Controller,
                icon: Icons.medical_services_outlined,
                hint: '3',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildLabeledInput(
                label: 'Приёмов на каб./день',
                controller: _capField2Controller,
                icon: Icons.people_outline_rounded,
                hint: '12',
              ),
            ),
          ],
        );
      case 'Образование':
        return Row(
          children: [
            Expanded(
              child: _buildLabeledInput(
                label: 'Число групп',
                controller: _capField1Controller,
                icon: Icons.groups_outlined,
                hint: '6',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildLabeledInput(
                label: 'Размер группы',
                controller: _capField2Controller,
                icon: Icons.person_add_alt_1_outlined,
                hint: '10',
              ),
            ),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildAnalyzerForm() {
    final avgCheckLabel = _selectedBusinessCategory == 'Образование'
        ? 'Оплата в месяц (сум) *'
        : _selectedBusinessCategory == 'Салоны красоты'
            ? 'Чек за час кресла (сум) *'
            : 'Средний чек (сум) *';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // 1. Категория бизнеса
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.storefront_rounded,
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedBusinessCategory,
                    isExpanded: true,
                    icon: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: AppColors.textSecondary,
                    ),
                    items: _businessCategories
                        .map(
                          (cat) => DropdownMenuItem(
                            value: cat,
                            child: Text(
                              cat,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() {
                          _selectedBusinessCategory = val;
                          _applyCategoryDefaults(val);
                        });
                        _loadPreviewLocations();
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 2. Средний чек + Площадь
        Row(
          children: [
            Expanded(
              child: _buildLabeledInput(
                label: avgCheckLabel,
                controller: _avgCheckController,
                icon: Icons.payments_outlined,
                hint: '65000',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildLabeledInput(
                label: 'Площадь (м²)',
                controller: _areaController,
                icon: Icons.square_foot_rounded,
                hint: '60',
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // 3. Аренда + ФОТ (обязательные)
        Row(
          children: [
            Expanded(
              child: _buildLabeledInput(
                label: 'Аренда в мес. (сум) *',
                controller: _rentMonthController,
                icon: Icons.home_work_outlined,
                hint: '12000000',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildLabeledInput(
                label: 'ФОТ в мес. (сум) *',
                controller: _fotMonthController,
                icon: Icons.badge_outlined,
                hint: '18000000',
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // 4. Вложения + Доля переменных затрат (%)
        Row(
          children: [
            Expanded(
              child: _buildLabeledInput(
                label: 'Вложения (сум)',
                controller: _investmentController,
                icon: Icons.account_balance_wallet_outlined,
                hint: '150000000',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildLabeledInput(
                label: 'Переменные затраты (%)',
                controller: _varShareController,
                icon: Icons.percent_rounded,
                hint: '70',
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // 5. Динамические поля мощности выбранной категории
        _buildCategoryCapacityRow(),
        const SizedBox(height: 8),

        // 6. Дополнительно: прочие постоянные расходы и текущие точки сети
        InkWell(
          onTap: () => setState(() => _showAdvanced = !_showAdvanced),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Icon(
                  _showAdvanced
                      ? Icons.expand_less_rounded
                      : Icons.tune_rounded,
                  size: 16,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _showAdvanced
                        ? 'Скрыть доп. параметры'
                        : 'Доп. параметры: прочие расходы, текущие точки сети',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_showAdvanced) ...[
          const SizedBox(height: 8),
          _buildLabeledInput(
            label: 'Прочие постоянные расходы в мес. (сум)',
            controller: _otherFixedController,
            icon: Icons.receipt_outlined,
            hint: '3000000',
          ),
          const SizedBox(height: 8),
          _buildLabeledInput(
            label: 'Координаты текущих точек (если расширение: lat, lon; ...)',
            controller: _existingCoordsController,
            icon: Icons.add_location_alt_outlined,
            hint: '41.3111, 69.2797; 41.2946, 69.2615',
            isNumeric: false,
          ),
        ],
        const SizedBox(height: 16),

        SizedBox(
          height: 48,
          child: ElevatedButton.icon(
            onPressed: _isAnalyzing ? null : _runAnalysis,
            icon: _isAnalyzing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.auto_awesome_rounded, size: 19),
            label: Text(
              _isAnalyzing ? 'Рассчитываем ячейки...' : 'Анализировать',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLabeledInput({
    required String label,
    required TextEditingController controller,
    required IconData icon,
    required String hint,
    bool isNumeric = true,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 42,
          child: TextField(
            controller: controller,
            keyboardType: isNumeric
                ? const TextInputType.numberWithOptions(decimal: true)
                : TextInputType.text,
            style:
                const TextStyle(fontSize: 13, color: AppColors.textPrimary),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle:
                  const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
              prefixIcon: Icon(icon, size: 16, color: AppColors.textMuted),
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              contentPadding: EdgeInsets.zero,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(11),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(11),
                borderSide:
                    const BorderSide(color: AppColors.primary, width: 1.5),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMapPreview() {
    final pins = _visiblePins;
    final initialCenter =
        _cityCenters[_selectedCity] ?? const LatLng(41.3111, 69.2650);

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFE7EEF6),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          children: [
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: initialCenter,
                initialZoom: 11.6,
                minZoom: 5,
                maxZoom: 18,
                onTap: (_, __) => setState(() => _activePinId = null),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'uz.bizmap.app',
                  tileBuilder: (context, tileWidget, tile) {
                    return ColorFiltered(
                      colorFilter: const ColorFilter.matrix(<double>[
                        0.92, 0.05, 0.05, 0, 12,
                        0.05, 0.92, 0.05, 0, 12,
                        0.05, 0.05, 0.96, 0, 18,
                        0,    0,    0,    1, 0,
                      ]),
                      child: tileWidget,
                    );
                  },
                ),
                MarkerLayer(
                  markers: pins.map((loc) {
                    final isSelected = _activePinId == loc.id;
                    final badgeColor = _scoreColor(loc.matchScore);
                    return Marker(
                      point: LatLng(loc.lat, loc.lng),
                      width: isSelected ? 235 : 82,
                      height: isSelected ? 84 : 52,
                      alignment: Alignment.topCenter,
                      child: GestureDetector(
                        onTap: () {
                          setState(() => _activePinId = loc.id);
                          final matched = BizMapController.instance.zones
                              .where((z) => z.cellId == loc.id);
                          if (matched.isNotEmpty) {
                            BizMapController.instance.selectZone(matched.first);
                          }
                        },
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected ? badgeColor : Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: badgeColor.withValues(alpha: 0.45),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.14),
                                    blurRadius: 8,
                                  ),
                                ],
                              ),
                              child: Text(
                                isSelected
                                    ? '${loc.matchScore}% • ${loc.district}'
                                    : '${loc.matchScore}%',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: isSelected ? Colors.white : badgeColor,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.location_on_rounded,
                              size: isSelected ? 34 : 28,
                              color: badgeColor,
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
            Positioned(
              top: 14,
              left: 14,
              child: InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => MapScreen(
                        initialCategory: _selectedBusinessCategory,
                        initialCity: _selectedCity,
                      ),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.open_in_full_rounded,
                        size: 14,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '$_selectedCity (${pins.length} зон)',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              right: 14,
              bottom: 14,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.1),
                      blurRadius: 10,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _mapControlButton(
                      icon: Icons.add_rounded,
                      onTap: () {
                        final zoom = _mapController.camera.zoom + 1;
                        _mapController.move(
                          _mapController.camera.center,
                          zoom.clamp(5, 18),
                        );
                      },
                    ),
                    const SizedBox(width: 28, child: Divider(height: 1)),
                    _mapControlButton(
                      icon: Icons.remove_rounded,
                      onTap: () {
                        final zoom = _mapController.camera.zoom - 1;
                        _mapController.move(
                          _mapController.camera.center,
                          zoom.clamp(5, 18),
                        );
                      },
                    ),
                    const SizedBox(width: 28, child: Divider(height: 1)),
                    _mapControlButton(
                      icon: Icons.near_me_outlined,
                      onTap: () {
                        setState(() => _activePinId = null);
                        _mapController.move(initialCenter, 11.6);
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _mapControlButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        width: 34,
        height: 34,
        child: Icon(icon, size: 18, color: AppColors.textPrimary),
      ),
    );
  }

  Widget _buildAboutSection(bool isMobile) {
    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 16 : 28),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.border),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'О проекте BizMap',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            SizedBox(height: 10),
            Text(
              'BizMap помогает предпринимателям Узбекистана выбирать оптимальные коммерческие локации на основе открытых государственных данных (data.egov.uz, stat.uz), анализа конкурентов и программ государственной поддержки.',
              style: TextStyle(
                fontSize: 14.5,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 920;

    return Scaffold(
      backgroundColor: AppColors.background,
      drawer: isMobile ? Drawer(child: _buildSidebar(isMobile: true)) : null,
      body: Row(
        children: [
          if (!isMobile)
            SizedBox(
              width: 240,
              child: _buildSidebar(isMobile: false),
            ),
          Expanded(
            child: Column(
              children: [
                _buildTopBar(isMobile: isMobile),
                Expanded(child: _buildActiveBody(isMobile)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebar({required bool isMobile}) {
    final navItems = [
      (Icons.home_rounded, 'Главная'),
      (Icons.bar_chart_rounded, 'Аналитика'),
      (Icons.account_balance_wallet_outlined, 'Финансирование'),
      (Icons.info_outline_rounded, 'О проекте'),
    ];

    return Container(
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 24, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const BizMapLogo(size: 26),
                const SizedBox(height: 28),
                ...List.generate(navItems.length, (index) {
                  final isActive = _selectedNavIndex == index;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: InkWell(
                      onTap: () {
                        setState(() => _selectedNavIndex = index);
                        if (isMobile) Navigator.pop(context);
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: isActive
                              ? AppColors.primaryLight
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              navItems[index].$1,
                              size: 20,
                              color: isActive
                                  ? AppColors.primary
                                  : AppColors.textSecondary,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              navItems[index].$2,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: isActive
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: isActive
                                    ? AppColors.primary
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: InkWell(
              onTap: _goBackToAuth,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 14,
                      backgroundColor: AppColors.primary,
                      child: Text(
                        widget.userName[0].toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        widget.userName,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.logout_rounded,
                      size: 16,
                      color: AppColors.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 115,
            width: double.infinity,
            child: ShaderMask(
              shaderCallback: (rect) {
                return const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black54,
                    Colors.black,
                  ],
                  stops: [0.0, 0.45, 1.0],
                ).createShader(rect);
              },
              blendMode: BlendMode.dstIn,
              child: Image.asset(
                'assets/image/dashboard.jpg',
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                errorBuilder: (_, __, ___) =>
                    Container(color: AppColors.primaryLight),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar({required bool isMobile}) {
    return Container(
      height: 66,
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 14 : 26),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          if (isMobile)
            Builder(
              builder: (ctx) => IconButton(
                icon: const Icon(Icons.menu_rounded),
                onPressed: () => Scaffold.of(ctx).openDrawer(),
              ),
            ),
          IconButton(
            tooltip: _selectedNavIndex == 0 ? 'Назад ко входу' : 'На главную',
            onPressed: () {
              if (_selectedNavIndex != 0) {
                setState(() => _selectedNavIndex = 0);
              } else {
                _goBackToAuth();
              }
            },
            icon: const Icon(
              Icons.arrow_back_rounded,
              size: 20,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            _selectedNavIndex == 0
                ? 'Подбор и анализ локации'
                : _selectedNavIndex == 1
                    ? 'Аналитика локации'
                    : _selectedNavIndex == 2
                        ? 'Финансирование'
                        : 'О проекте',
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(10),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedCity,
                icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
                items: _cities
                    .map(
                      (c) => DropdownMenuItem(
                        value: c,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.location_on_rounded,
                              size: 15,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 4),
                            Text(c),
                          ],
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val != null) {
                    setState(() => _selectedCity = val);
                    final center = _cityCenters[val];
                    if (center != null) {
                      _mapController.move(center, 11.6);
                    }
                    _loadPreviewLocations();
                  }
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}