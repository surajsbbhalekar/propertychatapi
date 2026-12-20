import 'dart:ui';
import 'package:flutter/material.dart';

class FilterScreen extends StatefulWidget {
  const FilterScreen({super.key});

  @override
  State<FilterScreen> createState() => _FilterScreenState();
}

class _FilterScreenState extends State<FilterScreen> {
  RangeValues _priceRange = const RangeValues(1000, 50000);
  String _selectedType = 'Residential';
  String _selectedCity = 'Mumbai';

  final List<String> _propertyTypes = ['Residential', 'Commercial', 'Land', 'Villa'];
  final List<String> _cities = ['Mumbai', 'Delhi', 'Bangalore', 'Pune', 'Ahmedabad'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text("Search Filters", style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFFDFCFB), Color(0xFFE2D1C3), Color(0xFFE0EAFC)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            // Background Bubbles
            Positioned(top: 100, left: -30, child: _buildBubble(120, Colors.green.withValues(alpha: 0.1))),
            Positioned(bottom: 50, right: -20, child: _buildBubble(150, Colors.blue.withValues(alpha: 0.05))),

            SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 10),

                    // --- 1. PROPERTY TYPE ---
                    _sectionTitle("Property Type"),
                    _buildGlassCard(
                      child: Wrap(
                        spacing: 10,
                        children: _propertyTypes.map((type) => ChoiceChip(
                          label: Text(type),
                          selected: _selectedType == type,
                          onSelected: (val) => setState(() => _selectedType = type),
                          selectedColor: Colors.green.shade700,
                          labelStyle: TextStyle(color: _selectedType == type ? Colors.white : Colors.black87),
                          backgroundColor: Colors.white.withValues(alpha: 0.5),
                        )).toList(),
                      ),
                    ),

                    const SizedBox(height: 25),

                    // --- 2. PRICE RANGE ---
                    _sectionTitle("Price Range (₹)"),
                    _buildGlassCard(
                      child: Column(
                        children: [
                          RangeSlider(
                            values: _priceRange,
                            min: 0,
                            max: 100000,
                            divisions: 20,
                            activeColor: Colors.green.shade700,
                            inactiveColor: Colors.green.withValues(alpha: 0.2),
                            labels: RangeLabels(
                              "₹${_priceRange.start.round()}",
                              "₹${_priceRange.end.round()}",
                            ),
                            onChanged: (values) => setState(() => _priceRange = values),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text("Min: ₹${_priceRange.start.round()}", style: const TextStyle(fontWeight: FontWeight.w600)),
                                Text("Max: ₹${_priceRange.end.round()}", style: const TextStyle(fontWeight: FontWeight.w600)),
                              ],
                            ),
                          )
                        ],
                      ),
                    ),

                    const SizedBox(height: 25),

                    // --- 3. CITY SELECTION ---
                    _sectionTitle("Select City"),
                    _buildGlassCard(
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _selectedCity,
                          isExpanded: true,
                          items: _cities.map((city) => DropdownMenuItem(
                            value: city,
                            child: Text(city),
                          )).toList(),
                          onChanged: (val) => setState(() => _selectedCity = val!),
                        ),
                      ),
                    ),

                    const SizedBox(height: 40),

                    // --- APPLY BUTTON ---
                    _buildApplyButton(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- UI Helpers ---

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 5, bottom: 10),
      child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87)),
    );
  }

  Widget _buildGlassCard({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.5)),
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _buildApplyButton() {
    return InkWell(
      onTap: () {
        // Return filters to previous screen
        Navigator.pop(context, {
          'type': _selectedType,
          'price': _priceRange,
          'city': _selectedCity,
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF2E7D32), Color(0xFF81C784)]),
          borderRadius: BorderRadius.circular(15),
          boxShadow: [BoxShadow(color: Colors.green.withValues(alpha: 0.3), blurRadius: 12, offset: const Offset(0, 4))],
        ),
        child: const Center(
          child: Text("Apply Filters", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
        ),
      ),
    );
  }

  Widget _buildBubble(double size, Color color) {
    return Container(width: size, height: size, decoration: BoxDecoration(shape: BoxShape.circle, color: color));
  }
}