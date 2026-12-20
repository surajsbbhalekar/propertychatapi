import 'dart:ui';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:spot365/helper/authtokenuser.dart';
import 'package:spot365/providers/auth_provider.dart';
import 'package:spot365/providers/credit_provider.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  String? token;
  File? _selectedImage;
  String? _profileImageUrl;

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _mobileController = TextEditingController();
  final _currentPassController = TextEditingController();
  final _newPassController = TextEditingController();
  final _confirmPassController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _initData();
  }

  Future<void> _initData() async {
    String? savedToken = await Authtokenuser.getToken();
    if (savedToken != null && mounted) {
      setState(() => token = savedToken);
      // Backend se details fetch karke controllers bharna
      _fetchUserDetails();
      Provider.of<CreditProvider>(context, listen: false).refresh(savedToken);
    }
  }

  Future<void> _fetchUserDetails() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final data = await authProvider.getUserDetails(token!);

    if (data != null && mounted) {
      setState(() {
        _nameController.text = data['name'] ?? '';
        _emailController.text = data['email'] ?? '';
        _mobileController.text = data['mobile'] ?? '';
        _profileImageUrl = data['profile_url'];
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose(); _emailController.dispose(); _mobileController.dispose();
    _currentPassController.dispose(); _newPassController.dispose(); _confirmPassController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Light Gradient Background
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFFDFCFB), Color(0xFFE2D1C3), Color(0xFFE0EAFC)], // Soft Light Colors
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            // Soft Bubbles for visual depth
            Positioned(top: -40, right: -40, child: _buildBubble(150, Colors.green.withValues(alpha: 0.1))),
            Positioned(bottom: 100, left: -50, child: _buildBubble(200, Colors.blue.withValues(alpha: 0.05))),

            SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Text(
                      "Profile Settings",
                      style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Colors.black87),
                    ),
                    const SizedBox(height: 25),

                    // --- PROFILE CARD ---
                    _buildGlassCard(
                      child: Column(
                        children: [
                          _buildProfileImage(),
                          const SizedBox(height: 20),
                          _buildGlassTextField(controller: _nameController, hint: "Full Name", icon: Icons.person_outline),
                          const SizedBox(height: 15),
                          _buildGlassTextField(controller: _emailController, hint: "Email Address", icon: Icons.mail_outline),
                          const SizedBox(height: 15),
                          _buildGlassTextField(controller: _mobileController, hint: "Mobile Number", icon: Icons.phone_iphone),
                          const SizedBox(height: 25),
                          _buildNeonButton("Update Profile", _handleUpdateProfile),
                        ],
                      ),
                    ),

                    const SizedBox(height: 25),

                    Consumer<CreditProvider>(builder: (context, credits, _) => _buildGlassCard(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Credits', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                        const SizedBox(height: 10),
                        if (credits.isLoading) const Center(child: CircularProgressIndicator())
                        else if (credits.hasError) const Text('Credits are temporarily unavailable')
                        else ...[
                          Text('Balance: ${credits.summary?.balance ?? 0}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                          Text('Earned: ${credits.summary?.lifetimeEarned ?? 0}  •  Spent: ${credits.summary?.lifetimeSpent ?? 0}'),
                          const SizedBox(height: 12),
                          ...credits.transactions.take(5).map((item) => ListTile(
                            dense: true, contentPadding: EdgeInsets.zero,
                            title: Text(item.type == 'property_reward' ? 'Property reward' : item.reason),
                            subtitle: item.propertyTitle == null ? null : Text(item.propertyTitle!),
                            trailing: Text(item.formattedAmount, style: TextStyle(color: item.amount >= 0 ? Colors.green : Colors.red, fontWeight: FontWeight.bold)),
                          )),
                        ],
                      ]),
                    )),

                    const SizedBox(height: 25),

                    // --- PASSWORD CARD ---
                    _buildGlassCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("Security", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          const SizedBox(height: 15),
                          _buildGlassTextField(controller: _currentPassController, hint: "Current Password", icon: Icons.lock_outline, isPass: true),
                          const SizedBox(height: 15),
                          _buildGlassTextField(controller: _newPassController, hint: "New Password", icon: Icons.lock_outline, isPass: true),
                          const SizedBox(height: 15),
                          _buildGlassTextField(controller: _confirmPassController, hint: "Confirm Password", icon: Icons.verified_user_outlined, isPass: true),
                          const SizedBox(height: 20),
                          _buildNeonButton("Change Password", _handleUpdatePassword, isShort: true),
                        ],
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

  // Updated Glass Card for Light Theme
  Widget _buildGlassCard({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.4), // Higher white opacity for light theme
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white.withValues(alpha: 0.5)),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 20, spreadRadius: 5)
              ]
          ),
          child: child,
        ),
      ),
    );
  }

  // Light Theme Glass TextField
  Widget _buildGlassTextField({required TextEditingController controller, required String hint, required IconData icon, bool isPass = false}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(15),
      ),
      child: TextField(
        controller: controller,
        obscureText: isPass,
        style: const TextStyle(color: Colors.black87),
        decoration: InputDecoration(
          prefixIcon: Icon(icon, color: Colors.green.shade700),
          hintText: hint,
          hintStyle: TextStyle(color: Colors.black38),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 15, horizontal: 10),
        ),
      ),
    );
  }

  Widget _buildNeonButton(String text, VoidCallback onTap, {bool isShort = false}) {
    return InkWell(
      onTap: onTap,
      child: Container(
        width: isShort ? 180 : double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF2E7D32), Color(0xFF81C784)]), // Green Gradient
          borderRadius: BorderRadius.circular(15),
          boxShadow: [BoxShadow(color: Colors.green.withValues(alpha: 0.3), blurRadius: 12, offset: const Offset(0, 4))],
        ),
        child: Center(
          child: Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
        ),
      ),
    );
  }

  Widget _buildProfileImage() {
    return Stack(
      children: [
        CircleAvatar(
          radius: 55,
          backgroundColor: Colors.white,
          backgroundImage: _selectedImage != null
              ? FileImage(_selectedImage!)
              : (_profileImageUrl != null ? NetworkImage(_profileImageUrl!) : null) as ImageProvider?,
          child: (_selectedImage == null && _profileImageUrl == null)
              ? Icon(Icons.person, size: 55, color: Colors.grey.shade400)
              : null,
        ),
        Positioned(
          bottom: 5,
          right: 5,
          child: GestureDetector(
            onTap: () async {
              final picker = ImagePicker();
              final picked = await picker.pickImage(source: ImageSource.gallery);
              if (picked != null) setState(() => _selectedImage = File(picked.path));
            },
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(color: Colors.green, shape: BoxShape.circle),
              child: const Icon(Icons.edit, size: 16, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBubble(double size, Color color) {
    return Container(width: size, height: size, decoration: BoxDecoration(shape: BoxShape.circle, color: color));
  }

  void _handleUpdateProfile() async{
    /* Call Provider Update Logic */
    if (_nameController.text.isEmpty || _emailController.text.isEmpty ||
        _mobileController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("All fields are required!"), // <--- Yahan use karein
          backgroundColor: Colors.orangeAccent,
        ),
      );
      return;
    }
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    bool success = await authProvider.updateProfile(
      name: _nameController.text.trim(),
      email: _emailController.text.trim(),
      mobile: _mobileController.text.trim(),
      imageFile: _selectedImage != null ? XFile(_selectedImage!.path) : null,
      token: token!,
    );

    if (!mounted) return;
    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Profile updated successfully!"),
            backgroundColor: Colors.green),
      );
      _fetchUserDetails(); // Refresh data
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Update failed. Please try again."),
            backgroundColor: Colors.red),
      );
    }
  }
  void _handleUpdatePassword() async{
    if (token == null || _currentPassController.text.isEmpty || _newPassController.text.isEmpty || _confirmPassController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please fill all password fields."), backgroundColor: Colors.orange),
      );
      return;
    }

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final result = await authProvider.updatePassword(
      _currentPassController.text,
      _newPassController.text,
      _confirmPassController.text,
      token!,
    );

    if (!mounted) return;
    if (result['success'] == true) {
      _currentPassController.clear();
      _newPassController.clear();
      _confirmPassController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Password changed successfully!"), backgroundColor: Colors.green),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result['message'] ?? "Error updating password"), backgroundColor: Colors.red),
      );
    }
  }
}
