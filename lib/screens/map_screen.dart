import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../core/app_colors.dart';
import '../models/data_item.dart';
import '../services/api_service.dart';
import 'analytics_screen.dart';

class MapScreen extends StatefulWidget {
  final String initialCategory;
  final String initialCity;

  const MapScreen({
    super.key,
    this.initialCategory = 'Все',
    this.initialCity = 'Ташкент',
  });

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final MapController _mapController = MapController();
  final ScrollController _sidebarScrollController = ScrollController();
  final ScrollController _categoryScrollController = ScrollController();

  late String _selectedCategory;
  late String _selectedCity;
  String _searchQuery = '';
  final Set<String> _selectedDistricts = {};
  int _minMatchScore = 70;
  BusinessLocation? _selectedLocation;
  List<BusinessLocation> _allLocations = mockLocations;

  final List<String> _categories = const [
    'Все',
    'Кафе и рестораны',
    'Магазины',
    'Аптеки',
    'Салоны красоты',
    'Медицина',
    'Образование',
  ];

  final List<String> _districts = const [
    'Алмазарский район',
    'Бектемирский район',
    'Мирабадский район',
    'Мирзо-Улугбекский район',
    'Сергелийский район',
    'Учтепинский район',
    'Чиланзарский район',
    'Шайхантахурский район',
    'Юнусабадский район',
    'Яккасарайский район',
    'Янгихаётский район',
    'Яшнабадский район',
  ];

  static const Map<String, LatLng> _cityCenters = {
    'Ташкент': LatLng(41.3111, 69.2650),
    'Самарканд': LatLng(39.6542, 66.9597),
    'Бухара': LatLng(39.7681, 64.4556),
    'Нукус': LatLng(42.4619, 59.6166),
  };

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory;
    _selectedCity = widget.initialCity;
    _fetchLocationsFromApi();
  }

  Future<void> _fetchLocationsFromApi() async {
    try {
      final data = await BizMapApiService.fetchLocations(city: _selectedCity);
      if (mounted && data.isNotEmpty) {
        setState(() => _allLocations = data);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _mapController.dispose();
    _sidebarScrollController.dispose();
    _categoryScrollController.dispose();
    super.dispose();
  }

  Color _scoreColor(int score) {
    if (score >= 85) return const Color(0xFF16A34A);
    if (score >= 75) return AppColors.primary;
    return const Color(0xFFD97706);
  }

  List<BusinessLocation> get _filteredLocations {
    final query = _searchQuery.toLowerCase().trim();

    return _allLocations.where((item) {
      if (item.city != _selectedCity) return false;
      if (_selectedCategory != 'Все' && item.category != _selectedCategory) {
        return false;
      }
      if (_selectedDistricts.isNotEmpty &&
          !_selectedDistricts.contains(item.district)) {
        return false;
      }
      if (item.matchScore < _minMatchScore) return false;
      if (query.isNotEmpty &&
          !item.title.toLowerCase().contains(query) &&
          !item.address.toLowerCase().contains(query) &&
          !item.district.toLowerCase().contains(query)) {
        return false;
      }
      return true;
    }).toList();
  }

  void _resetFilters() {
    setState(() {
      _selectedCategory = 'Все';
      _selectedDistricts.clear();
      _minMatchScore = 70;
      _searchQuery = '';
      _selectedLocation = null;
    });
  }

  Widget _buildFiltersPanel({required bool isMobile}) {
    return Container(
      width: 280,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(right: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Row(
                children: [
                  IconButton(
                    tooltip: isMobile ? 'Закрыть' : 'Назад',
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(
                      isMobile ? Icons.close_rounded : Icons.arrow_back_rounded,
                      size: 20,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Expanded(
                    child: Text(
                      'Параметры локаций',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: Scrollbar(
                controller: _sidebarScrollController,
                thumbVisibility: !isMobile,
                child: ListView(
                  controller: _sidebarScrollController,
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  padding: const EdgeInsets.all(18),
                  children: [
                    TextField(
                      onChanged: (v) => setState(() => _searchQuery = v),
                      style: const TextStyle(fontSize: 13.5),
                      decoration: InputDecoration(
                        hintText: 'Поиск по району, улице...',
                        hintStyle: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textMuted,
                        ),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          size: 18,
                          color: AppColors.textMuted,
                        ),
                        filled: true,
                        fillColor: AppColors.background,
                        contentPadding: EdgeInsets.zero,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Районы города (12)',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ..._districts.map((district) {
                      final checked = _selectedDistricts.contains(district);
                      return CheckboxListTile(
                        value: checked,
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        activeColor: AppColors.primary,
                        title: Text(
                          district.replaceAll(' район', ''),
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        onChanged: (val) {
                          setState(() {
                            if (val == true) {
                              _selectedDistricts.add(district);
                            } else {
                              _selectedDistricts.remove(district);
                            }
                          });
                        },
                      );
                    }),
                    const Divider(height: 24),
                    const Text(
                      'Индекс привлекательности',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ...[
                      (70, 'Все перспективные (70%+)'),
                      (80, 'Высокий потенциал (80%+)'),
                      (88, 'Топ-локации (88%+)'),
                    ].map(
                      (item) => RadioListTile<int>(
                        value: item.$1,
                        groupValue: _minMatchScore,
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        activeColor: AppColors.primary,
                        title: Text(
                          item.$2,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => _minMatchScore = val);
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 42,
                      child: ElevatedButton(
                        onPressed: _resetFilters,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryLight,
                          foregroundColor: AppColors.primary,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text(
                          'Сбросить фильтры',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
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

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 820;
    final locations = _filteredLocations;
    final initialCenter =
        _cityCenters[_selectedCity] ?? const LatLng(41.3111, 69.2650);

    return ScrollConfiguration(
      behavior: const MaterialScrollBehavior().copyWith(
        dragDevices: {
          PointerDeviceKind.mouse,
          PointerDeviceKind.touch,
          PointerDeviceKind.stylus,
          PointerDeviceKind.trackpad,
        },
      ),
      child: Scaffold(
        backgroundColor: AppColors.background,
        drawer: isMobile ? Drawer(child: _buildFiltersPanel(isMobile: true)) : null,
        body: SafeArea(
          child: Row(
            children: [
              if (!isMobile) _buildFiltersPanel(isMobile: false),
              Expanded(
                child: Column(
                  children: [
                    Container(
                      height: 62,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        border:
                            Border(bottom: BorderSide(color: AppColors.border)),
                      ),
                      child: Row(
                        children: [
                          if (isMobile) ...[
                            IconButton(
                              tooltip: 'Назад',
                              onPressed: () => Navigator.pop(context),
                              icon: const Icon(Icons.arrow_back_rounded, size: 20),
                            ),
                            Builder(
                              builder: (ctx) => IconButton(
                                tooltip: 'Фильтры районов',
                                onPressed: () => Scaffold.of(ctx).openDrawer(),
                                icon: const Icon(
                                  Icons.tune_rounded,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ],
                          Expanded(
                            child: ListView.separated(
                              controller: _categoryScrollController,
                              scrollDirection: Axis.horizontal,
                              physics: const BouncingScrollPhysics(
                                parent: AlwaysScrollableScrollPhysics(),
                              ),
                              itemCount: _categories.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 8),
                              itemBuilder: (context, index) {
                                final cat = _categories[index];
                                final isSelected = _selectedCategory == cat;
                                return Center(
                                  child: ChoiceChip(
                                    label: Text(cat),
                                    selected: isSelected,
                                    onSelected: (_) => setState(
                                        () => _selectedCategory = cat),
                                    selectedColor: AppColors.primary,
                                    backgroundColor: AppColors.background,
                                    labelStyle: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: isSelected
                                          ? Colors.white
                                          : AppColors.textPrimary,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(20),
                                      side: BorderSide.none,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Stack(
                        children: [
                          FlutterMap(
                            mapController: _mapController,
                            options: MapOptions(
                              initialCenter: initialCenter,
                              initialZoom: 11.4,
                              minZoom: 5,
                              maxZoom: 18,
                              onTap: (_, __) =>
                                  setState(() => _selectedLocation = null),
                            ),
                            children: [
                              TileLayer(
                                urlTemplate:
                                    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                userAgentPackageName: 'uz.bizmap.app',
                                tileBuilder: (context, tileWidget, tile) {
                                  return ColorFiltered(
                                    colorFilter:
                                        const ColorFilter.matrix(<double>[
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
                                markers: locations.map((loc) {
                                  final isSelected =
                                      _selectedLocation?.id == loc.id;
                                  final badgeColor =
                                      _scoreColor(loc.matchScore);
                                  return Marker(
                                    point: LatLng(loc.lat, loc.lng),
                                    width: 135,
                                    height: 56,
                                    alignment: Alignment.topCenter,
                                    child: GestureDetector(
                                      onTap: () => setState(
                                          () => _selectedLocation = loc),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 9,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isSelected
                                                  ? badgeColor
                                                  : Colors.white,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              border: Border.all(
                                                color: badgeColor
                                                    .withValues(alpha: 0.45),
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.black
                                                      .withValues(alpha: 0.14),
                                                  blurRadius: 6,
                                                ),
                                              ],
                                            ),
                                            child: Text(
                                              '${loc.matchScore}% совп.',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w800,
                                                color: isSelected
                                                    ? Colors.white
                                                    : badgeColor,
                                              ),
                                            ),
                                          ),
                                          Icon(
                                            Icons.location_on_rounded,
                                            size: isSelected ? 32 : 28,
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
                            top: 12,
                            left: 12,
                            right: isMobile ? 64 : null,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.08),
                                    blurRadius: 10,
                                  ),
                                ],
                              ),
                              child: Wrap(
                                spacing: 10,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    'Перспективных зон: ${locations.length}',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  _legendDot(
                                    const Color(0xFF16A34A),
                                    '85%+ идеально',
                                  ),
                                  _legendDot(AppColors.primary, '75%+ хорошо'),
                                ],
                              ),
                            ),
                          ),
                          Positioned(
                            right: 12,
                            top: 12,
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
                                  IconButton(
                                    icon:
                                        const Icon(Icons.add_rounded, size: 20),
                                    onPressed: () {
                                      final zoom =
                                          _mapController.camera.zoom + 1;
                                      _mapController.move(
                                        _mapController.camera.center,
                                        zoom.clamp(5, 18),
                                      );
                                    },
                                  ),
                                  const SizedBox(
                                    width: 28,
                                    child: Divider(height: 1),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.remove_rounded,
                                        size: 20),
                                    onPressed: () {
                                      final zoom =
                                          _mapController.camera.zoom - 1;
                                      _mapController.move(
                                        _mapController.camera.center,
                                        zoom.clamp(5, 18),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (_selectedLocation != null)
                            Positioned(
                              left: 12,
                              right: 12,
                              bottom: 12,
                              child: _buildSelectedLocationCard(
                                _selectedLocation!,
                                isMobile: isMobile,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildSelectedLocationCard(BusinessLocation loc,
      {required bool isMobile}) {
    final badgeColor = _scoreColor(loc.matchScore);

    return Container(
      padding: EdgeInsets.all(isMobile ? 14 : 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${loc.matchScore}%',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: badgeColor,
                      ),
                    ),
                    Text(
                      'совп.',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: badgeColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Зона: ${loc.address}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${loc.district} • ${loc.category}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => setState(() => _selectedLocation = null),
                icon:
                    const Icon(Icons.close_rounded, color: AppColors.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AnalyticsScreen(
                      selectedCity: loc.city,
                      selectedDistrict: loc.district,
                      selectedCategory: loc.category,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.analytics_outlined, size: 16),
              label: const Text(
                'Аналитика района',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
