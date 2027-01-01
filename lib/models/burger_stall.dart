import 'package:cloud_firestore/cloud_firestore.dart';

class BurgerStall {
  final String id;
  final String name;
  final String location;
  final String specialty;
  final String priceRange;
  final String operatingHours;
  final bool isOpen;
  final int supportCount;
  final List<String> supportedBy;
  final String vendorId;
  final double latitude;
  final double longitude;
  final String? imageBase64;

  BurgerStall({
    required this.id,
    required this.name,
    required this.location,
    required this.specialty,
    required this.priceRange,
    required this.operatingHours,
    this.isOpen = true,
    this.supportCount = 0,
    this.supportedBy = const [],
    required this.vendorId,
    this.latitude = 5.3296,
    this.longitude = 103.1370,
    this.imageBase64,
  });

  factory BurgerStall.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final rawSupportedBy = List<String>.from(data['supportedBy'] ?? []);
    return BurgerStall(
      id: doc.id,
      name: data['name'] ?? 'Local Burger Stall',
      location: data['location'] ?? 'Location not specified',
      specialty: data['specialty'] ?? 'Burger Special',
      priceRange: data['priceRange'] ?? 'RM 5 - RM 12',
      operatingHours: data['operatingHours'] ?? '6:00 PM - 12:00 AM',
      isOpen: data['isOpen'] ?? true,
      supportCount: rawSupportedBy.isNotEmpty
          ? rawSupportedBy.length
          : (data['supportCount'] ?? 0),
      supportedBy: rawSupportedBy,
      vendorId: data['vendorId'] ?? '',
      latitude: (data['latitude'] ?? 5.3296).toDouble(),
      longitude: (data['longitude'] ?? 103.1370).toDouble(),
      imageBase64: data['imageBase64'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'location': location,
      'specialty': specialty,
      'priceRange': priceRange,
      'operatingHours': operatingHours,
      'isOpen': isOpen,
      'supportCount': supportedBy.length,
      'supportedBy': supportedBy,
      'vendorId': vendorId,
      'latitude': latitude,
      'longitude': longitude,
      'imageBase64': imageBase64,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }
}