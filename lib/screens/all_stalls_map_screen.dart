import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../models/burger_stall.dart';
import '../providers/stall_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/floating_bottom_nav.dart';
import 'stall_detail_screen.dart';

class AllStallsMapScreen extends StatefulWidget {
  final String currentUserName;

  const AllStallsMapScreen({
    super.key,
    required this.currentUserName,
  });

  @override
  State<AllStallsMapScreen> createState() => _AllStallsMapScreenState();
}

class _AllStallsMapScreenState extends State<AllStallsMapScreen> {
  BurgerStall? _selectedStall;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.warmCream,
      extendBody: true,
      bottomNavigationBar: FloatingBottomNav(
        currentRoute: 'map',
        currentUserName: widget.currentUserName,
      ),
      appBar: AppBar(
        backgroundColor: AppColors.burntOrange,
        foregroundColor: Colors.white,
        title: const Text(
          'All Burger Stalls Map',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: Consumer<StallProvider>(
        builder: (context, provider, _) {
          final stalls = provider.stalls;
          final initialCenter = stalls.isNotEmpty
              ? LatLng(stalls.first.latitude, stalls.first.longitude)
              : const LatLng(5.3296, 103.1370); // Pusat Kuala Terengganu

          return Stack(
            children: [
              // Peta Interaktif Penuh
              FlutterMap(
                options: MapOptions(
                  initialCenter: initialCenter,
                  initialZoom: 13.5,
                  onTap: (_, __) {
                    setState(() => _selectedStall = null);
                  },
                ),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.example.burger_hunting',
                  ),
                  MarkerLayer(
                    markers: stalls.map((stall) {
                      final isSelected = _selectedStall?.id == stall.id;
                      return Marker(
                        point: LatLng(stall.latitude, stall.longitude),
                        width: isSelected ? 64 : 52,
                        height: isSelected ? 64 : 52,
                        child: GestureDetector(
                          onTap: () {
                            setState(() => _selectedStall = stall);
                          },
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.burntOrange
                                      : (stall.isOpen
                                      ? AppColors.vibrantOrange
                                      : Colors.grey.shade700),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.brightYellow,
                                    width: isSelected ? 3 : 2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.3),
                                      blurRadius: 6,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.lunch_dining_rounded,
                                  color: Colors.white,
                                  size: 22,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),

              // Petunjuk Bilangan Gerai di Atas
              Positioned(
                top: 14,
                left: 16,
                right: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.95),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.amberGold),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${stalls.length} Burger Stalls Found',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          color: AppColors.burntOrange,
                        ),
                      ),
                      const Text(
                        'Tap pin for details',
                        style: TextStyle(fontSize: 12, color: Colors.black54),
                      ),
                    ],
                  ),
                ),
              ),

              // Kad Pratonton Bawah Apabila Pin Ditekan (dinaikkan supaya tak bertindih dengan floating nav)
              if (_selectedStall != null)
                Positioned(
                  bottom: 92,
                  left: 16,
                  right: 16,
                  child: Card(
                    elevation: 6,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: const BorderSide(color: AppColors.burntOrange, width: 1.5),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  _selectedStall!.name,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    color: AppColors.burntOrange,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: _selectedStall!.isOpen
                                      ? Colors.green.shade700
                                      : Colors.red.shade800,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  _selectedStall!.isOpen ? 'OPEN' : 'CLOSED',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Specialty: ${_selectedStall!.specialty} • ${_selectedStall!.priceRange}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _selectedStall!.location,
                            style: const TextStyle(fontSize: 13, color: Colors.black54),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            height: 44,
                            child: ElevatedButton.icon(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => StallDetailScreen(
                                      stall: _selectedStall!,
                                      currentUserName: widget.currentUserName,
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.storefront_rounded, size: 18),
                              label: const Text(
                                'VIEW DETAILS & REVIEWS',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.vibrantOrange,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}