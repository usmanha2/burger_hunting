import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:image_picker/image_picker.dart';
import '../models/burger_stall.dart';
import '../providers/stall_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/floating_bottom_nav.dart';

class AddStallScreen extends StatefulWidget {
  final BurgerStall? existingStall;

  const AddStallScreen({super.key, this.existingStall});

  @override
  State<AddStallScreen> createState() => _AddStallScreenState();
}

class _AddStallScreenState extends State<AddStallScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _locationController;
  late TextEditingController _specialtyController;
  late TextEditingController _priceController;
  late TextEditingController _hoursController;
  bool _isSubmitting = false;

  late LatLng _pickedLocation;
  String? _imageBase64;
  final ImagePicker _picker = ImagePicker();

  bool get _isEditMode => widget.existingStall != null;

  @override
  void initState() {
    super.initState();
    final stall = widget.existingStall;
    _nameController = TextEditingController(text: stall?.name ?? '');
    _locationController = TextEditingController(text: stall?.location ?? '');
    _specialtyController = TextEditingController(text: stall?.specialty ?? '');
    _priceController = TextEditingController(text: stall?.priceRange ?? '');
    _hoursController = TextEditingController(
      text: stall?.operatingHours ?? '6:00 PM - 12:00 AM',
    );
    _pickedLocation = LatLng(
      stall?.latitude ?? 5.3296,
      stall?.longitude ?? 103.1370,
    );
    _imageBase64 = stall?.imageBase64;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _locationController.dispose();
    _specialtyController.dispose();
    _priceController.dispose();
    _hoursController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 600,
        imageQuality: 65, // Mampatkan supaya laju dalam Firestore
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      setState(() {
        _imageBase64 = base64Encode(bytes);
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to select image: $e'),
          backgroundColor: AppColors.burntOrange,
        ),
      );
    }
  }

  void _showImageSourceDialog() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_rounded, color: AppColors.vibrantOrange),
              title: const Text('Choose from Gallery'),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded, color: AppColors.burntOrange),
              title: const Text('Take Photo (Camera)'),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.camera);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submitStall() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);

    try {
      final provider = Provider.of<StallProvider>(context, listen: false);

      if (_isEditMode) {
        final updatedStall = BurgerStall(
          id: widget.existingStall!.id,
          name: _nameController.text.trim(),
          location: _locationController.text.trim(),
          specialty: _specialtyController.text.trim(),
          priceRange: _priceController.text.trim(),
          operatingHours: _hoursController.text.trim(),
          isOpen: widget.existingStall!.isOpen,
          supportCount: widget.existingStall!.supportCount,
          supportedBy: widget.existingStall!.supportedBy,
          vendorId: widget.existingStall!.vendorId,
          latitude: _pickedLocation.latitude,
          longitude: _pickedLocation.longitude,
          imageBase64: _imageBase64,
        );

        await provider.updateStall(updatedStall);

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Stall details & photo updated successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, updatedStall);
      } else {
        final uid = FirebaseAuth.instance.currentUser?.uid ?? 'anonymous_vendor';
        final newStall = BurgerStall(
          id: '',
          name: _nameController.text.trim(),
          location: _locationController.text.trim(),
          specialty: _specialtyController.text.trim(),
          priceRange: _priceController.text.trim(),
          operatingHours: _hoursController.text.trim(),
          vendorId: uid,
          latitude: _pickedLocation.latitude,
          longitude: _pickedLocation.longitude,
          imageBase64: _imageBase64,
        );

        await provider.addStall(newStall);

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Burger stall and photo listed successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to save stall: $e'),
          backgroundColor: AppColors.burntOrange,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.warmCream,
      appBar: AppBar(
        backgroundColor: AppColors.burntOrange,
        foregroundColor: Colors.white,
        title: Text(_isEditMode ? 'Edit Stall Details' : 'Register Burger Stall'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Kotak Muat Naik Gambar Gerai
              const Text(
                'Stall / Signature Burger Photo',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.burntOrange,
                ),
              ),
              const SizedBox(height: 8),
              GestureDetector(
                onTap: _showImageSourceDialog,
                child: Container(
                  height: 260,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.burntOrange,
                      width: 1.5,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _imageBase64 != null && _imageBase64!.isNotEmpty
                      ? Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.memory(
                        base64Decode(_imageBase64!),
                        fit: BoxFit.cover,
                      ),
                      Positioned(
                        bottom: 10,
                        right: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.edit, color: Colors.white, size: 16),
                              SizedBox(width: 4),
                              Text(
                                'Change Photo',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  )
                      : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_a_photo_rounded,
                        size: 46,
                        color: AppColors.vibrantOrange.withValues(alpha: 0.8),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Tap to upload stall photo',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.burntOrange,
                        ),
                      ),
                      const Text(
                        'Gallery or Camera',
                        style: TextStyle(fontSize: 12, color: Colors.black54),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),

              _buildField(
                controller: _nameController,
                label: 'Burger Stall Name',
                hint: 'e.g., Abang Din Special Burger',
                icon: Icons.storefront,
              ),
              const SizedBox(height: 14),
              _buildField(
                controller: _locationController,
                label: 'Address / Landmark',
                hint: 'e.g., In front of Masjid Batu Buruk, Kuala Terengganu',
                icon: Icons.location_on_outlined,
              ),
              const SizedBox(height: 14),
              _buildField(
                controller: _specialtyController,
                label: 'Must-Try Menu (Specialty)',
                hint: 'e.g., Double Cheese Flooded Beef Burger',
                icon: Icons.lunch_dining_outlined,
              ),
              const SizedBox(height: 14),
              _buildField(
                controller: _priceController,
                label: 'Price Range',
                hint: 'e.g., RM 4.50 - RM 12.00',
                icon: Icons.payments_outlined,
              ),
              const SizedBox(height: 14),
              _buildField(
                controller: _hoursController,
                label: 'Operating Hours',
                hint: 'e.g., 6:00 PM - 12:30 AM',
                icon: Icons.access_time,
              ),
              const SizedBox(height: 20),

              const Text(
                'Pin Stall Location (Tap map to change):',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.burntOrange,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                height: 220,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.burntOrange, width: 2),
                ),
                clipBehavior: Clip.antiAlias,
                child: FlutterMap(
                  options: MapOptions(
                    initialCenter: _pickedLocation,
                    initialZoom: 14.5,
                    onTap: (tapPosition, point) {
                      setState(() {
                        _pickedLocation = point;
                      });
                    },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.burger_hunting',
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: _pickedLocation,
                          width: 48,
                          height: 48,
                          child: const Icon(
                            Icons.location_on,
                            color: AppColors.burntOrange,
                            size: 44,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Selected coordinates: ${_pickedLocation.latitude.toStringAsFixed(4)}, ${_pickedLocation.longitude.toStringAsFixed(4)}',
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
              const SizedBox(height: 24),

              SizedBox(
                height: 54,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submitStall,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.vibrantOrange,
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: AppColors.burntOrange, width: 1.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _isSubmitting
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text(
                    _isEditMode
                        ? 'SAVE CHANGES'
                        : 'SAVE & PUBLISH STALL',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
  }) {
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, color: AppColors.vibrantOrange),
        filled: true,
        fillColor: Colors.white,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.burntOrange, width: 2),
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      validator: (val) =>
      (val == null || val.trim().isEmpty) ? 'Please fill in this field' : null,
    );
  }
}