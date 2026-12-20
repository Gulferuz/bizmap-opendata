import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../core/app_colors.dart';
import '../models/data_item.dart';
import '../services/api_service.dart';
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
  String? _selectedBusinessCategory;
  String? _selectedDistrict;
  String? _selectedSpaceType;
  final _budgetController = TextEditingController();
  final _areaController = TextEditingController();
  final _termController = TextEditingController();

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

  final List<String> _districts = const [
    'Мирзо-Улугбекский район',
    'Юнусабадский район',
    'Яккасарайский район',
    'Чиланзарский район',
    'Шайхантахурский район',
    'Мирабадский район',
  ];

  final List<String> _spaceTypes = const [
    'Торговое помещение',
    'Офисное помещение',
    'Стрит-ритейл (1 этаж)',
    'Помещение в ТРЦ',
  ];

  @override
  void initState() {
    super.initState();
    _loadPreviewLocations();
  }

  @override
  void dispose() {
    _budgetController.dispose();
    _areaController.dispose();
    _termController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _loadPreviewLocations() async {
    try {
      final budget = int.tryParse(_budgetController.text.trim());
      final area = double.tryParse(_areaController.text.trim());
      final data = await BizMapApiService.fetchLocations(
        city: _selectedCity,
        category: _selectedBusinessCategory,
        district: _selectedDistrict,
        maxBudget: budget,
        targetArea: area,
      );
      if (mounted && data.isNotEmpty) {
        setState(() => _serverLocations = data);
      }
    } catch (_) {
      // Фоллбэк на локальные данные, если сервер недоступен
    }
  }

  List<BusinessLocation> get _visiblePins {
    return _serverLocations.where((loc) {
      if (loc.city != _selectedCity) return false;
      if (_selectedBusinessCategory != null &&
          loc.category != _selectedBusinessCategory) {
        return false;
      }
      if (_selectedDistrict != null && loc.district != _selectedDistrict) {
        return false;
      }
      return true;
    }).toList();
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

  void _runAnalysis() {
    _loadPreviewLocations();
    setState(() {
      _selectedNavIndex = 1;
    });
  }

  Widget _buildActiveBody(bool isMobile) {
    switch (_selectedNavIndex) {
      case 1:
        return AnalyticsScreen(
          selectedCity: _selectedCity,
          selectedCategory: _selectedBusinessCategory ?? 'Все категории',
          selectedDistrict: _selectedDistrict ?? 'Все районы',
          budgetUsd: int.tryParse(_budgetController.text.trim()),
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
                  SizedBox(height: 340, child: _buildMapPreview()),
                ],
              )
            : SizedBox(
                height: 350,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(flex: 11, child: _buildAnalyzerForm()),
                    const SizedBox(width: 24),
                    Expanded(flex: 12, child: _buildMapPreview()),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildAnalyzerForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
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
                        hint: const Text(
                          'Выберите категорию бизнеса',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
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
                          setState(() => _selectedBusinessCategory = val);
                          _loadPreviewLocations();
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildDropdownBox(
                    icon: Icons.location_on_outlined,
                    hint: 'Район города',
                    value: _selectedDistrict,
                    items: _districts,
                    onChanged: (val) {
                      setState(() => _selectedDistrict = val);
                      _loadPreviewLocations();
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildDropdownBox(
                    icon: Icons.business_center_outlined,
                    hint: 'Формат точки',
                    value: _selectedSpaceType,
                    items: _spaceTypes,
                    onChanged: (val) =>
                        setState(() => _selectedSpaceType = val),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildInputBox(
                    controller: _budgetController,
                    icon: Icons.attach_money_rounded,
                    hint: 'Бюджет (\$/мес)',
                    keyboardType: TextInputType.number,
                    onChanged: (_) => _loadPreviewLocations(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildInputBox(
                    controller: _areaController,
                    icon: Icons.bar_chart_rounded,
                    hint: 'Площадь (м²)',
                    keyboardType: TextInputType.number,
                    onChanged: (_) => _loadPreviewLocations(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: 0.485,
              child: _buildInputBox(
                controller: _termController,
                icon: Icons.calendar_today_outlined,
                hint: 'Срок (мес.)',
                keyboardType: TextInputType.number,
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        SizedBox(
          height: 50,
          child: ElevatedButton.icon(
            onPressed: _runAnalysis,
            icon: const Icon(Icons.auto_awesome_rounded, size: 19),
            label: const Text(
              'Анализировать',
              style: TextStyle(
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

  Widget _buildDropdownBox({
    required IconData icon,
    required String hint,
    required String? value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.textMuted),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: value,
                isExpanded: true,
                hint: Text(
                  hint,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textMuted,
                  ),
                ),
                icon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: AppColors.textMuted,
                ),
                items: items
                    .map(
                      (e) => DropdownMenuItem(
                        value: e,
                        child: Text(
                          e,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: onChanged,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputBox({
    required TextEditingController controller,
    required IconData icon,
    required String hint,
    TextInputType? keyboardType,
    ValueChanged<String>? onChanged,
  }) {
    return SizedBox(
      height: 46,
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        onChanged: onChanged,
        style: const TextStyle(fontSize: 13.5, color: AppColors.textPrimary),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(fontSize: 13, color: AppColors.textMuted),
          prefixIcon: Icon(icon, size: 18, color: AppColors.textMuted),
          filled: true,
          fillColor: const Color(0xFFF8FAFC),
          contentPadding: EdgeInsets.zero,
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
          ),
        ),
      ),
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
                initialZoom: 12.2,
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
                      width: isSelected ? 225 : 74,
                      height: isSelected ? 84 : 52,
                      alignment: Alignment.topCenter,
                      child: GestureDetector(
                        onTap: () => setState(() => _activePinId = loc.id),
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
                                    ? '${loc.matchScore}\% •${loc.address}'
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
                        initialCategory: _selectedBusinessCategory ?? 'Все',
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
                        '$_selectedCity (${pins.length} точек)',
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
                        _mapController.move(initialCenter, 12.2);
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
                      _mapController.move(center, 12.2);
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