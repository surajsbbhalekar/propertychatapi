import 'dart:typed_data';
import '../services/auth_api.dart';
import '../services/chat_push_service.dart';
import 'auth_screen.dart';
import '../ui/spot_theme.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:spot365/helper/authtokenuser.dart';
import 'package:spot365/providers/auth_provider.dart';
import 'package:spot365/providers/credit_provider.dart';
import '../providers/theme_provider.dart';
import 'link_web_device_screen.dart';
import 'wish_list.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  String? token;
  XFile? _selectedImage;
  Uint8List? _selectedImageBytes;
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
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile', style: TextStyle(fontWeight: FontWeight.w800))),
      backgroundColor: SpotTheme.wall(context),
      body: SafeArea(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 820), child: ListView(padding: const EdgeInsets.fromLTRB(16, 20, 16, 24), children: [
        Center(child: _buildProfileImage()),
        const SizedBox(height: 14),
        Text(_nameController.text.isEmpty ? 'Your profile' : _nameController.text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        if (_emailController.text.isNotEmpty) Text(_emailController.text, textAlign: TextAlign.center, style: TextStyle(color: scheme.onSurfaceVariant)),
        const SizedBox(height: 24),
        _panel(child: ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.favorite_border, color: scheme.primary), title: const Text('My wishlist', style: TextStyle(fontWeight: FontWeight.w600)), trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => WishlistScreen())))),
        const SizedBox(height: 8),
        _panel(child: ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.qr_code_scanner, color: scheme.primary), title: const Text('Link web device', style: TextStyle(fontWeight: FontWeight.w600)), subtitle: const Text('Use Spot365 on your computer'), trailing: const Icon(Icons.chevron_right), onTap: token == null ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => LinkWebDeviceScreen(token: token!))))),
        const SizedBox(height: 8),
        _panel(child: SwitchListTile(contentPadding: EdgeInsets.zero, secondary: Icon(Icons.dark_mode_outlined, color: scheme.primary), title: const Text('Appearance · Dark mode', style: TextStyle(fontWeight: FontWeight.w600)), value: context.watch<ThemeProvider>().isDark, onChanged: (_) => context.read<ThemeProvider>().toggleTheme())),
        const SizedBox(height: 8),
        _panel(child: ExpansionTile(
          tilePadding: EdgeInsets.zero, childrenPadding: const EdgeInsets.only(bottom: 12), leading: Icon(Icons.person_outline, color: scheme.primary),
          title: const Text('Edit profile', style: TextStyle(fontWeight: FontWeight.w600)), children: [
            _field(controller: _nameController, hint: 'Full Name', icon: Icons.person_outline), const SizedBox(height: 12),
            _field(controller: _emailController, hint: 'Email Address', icon: Icons.mail_outline), const SizedBox(height: 12),
            _field(controller: _mobileController, hint: 'Mobile Number', icon: Icons.phone_iphone), const SizedBox(height: 16),
            SizedBox(width: double.infinity, child: FilledButton(onPressed: token == null ? null : _handleUpdateProfile, child: const Text('Update profile'))),
          ],
        )),
        const SizedBox(height: 8),
        Consumer<CreditProvider>(builder: (context, credits, _) => _panel(child: ExpansionTile(
          tilePadding: EdgeInsets.zero, leading: Icon(Icons.stars_outlined, color: scheme.primary), title: const Text('Credits', style: TextStyle(fontWeight: FontWeight.w600)),
          subtitle: credits.isLoading || credits.hasError ? null : Text('Balance: ${credits.summary?.balance ?? 0}'), children: [
            if (credits.isLoading) const Center(child: CircularProgressIndicator())
            else if (credits.hasError) const Text('Credits are temporarily unavailable')
            else ...[
              Text('Earned: ${credits.summary?.lifetimeEarned ?? 0} • Spent: ${credits.summary?.lifetimeSpent ?? 0}'),
              ...credits.transactions.take(5).map((item) => ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text(item.type == 'property_reward' ? 'Property reward' : item.reason), subtitle: item.propertyTitle == null ? null : Text(item.propertyTitle!), trailing: Text(item.formattedAmount, style: TextStyle(color: item.amount >= 0 ? scheme.primary : scheme.error, fontWeight: FontWeight.w700)))),
            ],
          ],
        ))),
        const SizedBox(height: 8),
        _panel(child: ExpansionTile(tilePadding: EdgeInsets.zero, childrenPadding: const EdgeInsets.only(bottom: 12), leading: Icon(Icons.lock_outline, color: scheme.primary), title: const Text('Privacy & security', style: TextStyle(fontWeight: FontWeight.w600)), children: [
          _field(controller: _currentPassController, hint: 'Current Password', icon: Icons.lock_outline, isPass: true), const SizedBox(height: 12),
          _field(controller: _newPassController, hint: 'New Password', icon: Icons.lock_outline, isPass: true), const SizedBox(height: 12),
          _field(controller: _confirmPassController, hint: 'Confirm Password', icon: Icons.verified_user_outlined, isPass: true), const SizedBox(height: 16),
          SizedBox(width: double.infinity, child: FilledButton(onPressed: token == null ? null : _handleUpdatePassword, child: const Text('Change password'))),
        ])),
        const SizedBox(height: 8),
        _panel(child: ListTile(contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.logout, color: scheme.error), title: Text('Log out', style: TextStyle(color: scheme.error, fontWeight: FontWeight.w600)),
          trailing: const Icon(Icons.chevron_right), onTap: _logout)),
      ])))),
    );
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Log out?'), actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Log out')),
      ],
    ));
    if (confirm != true || !mounted) return;
    try {
      if (token != null) await AuthApi.logout(token!);
      await ChatPushService.instance.logout();
      await Authtokenuser.removetoken();
      if (!mounted) return;
      context.read<AuthProvider>().clearSession();
      Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const AuthScreen()), (_) => false);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not log out. Please retry.')));
    }
  }

  Widget _panel({required Widget child}) {
    final scheme = Theme.of(context).colorScheme;
    return Card(elevation: 0, margin: EdgeInsets.zero, color: scheme.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15), side: BorderSide(color: scheme.outlineVariant)), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4), child: child));
  }

  Widget _field({required TextEditingController controller, required String hint, required IconData icon, bool isPass = false}) {
    return TextField(controller: controller, obscureText: isPass, decoration: InputDecoration(prefixIcon: Icon(icon), labelText: hint, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))));
  }

  Widget _buildProfileImage() {
    return Stack(
      children: [
        CircleAvatar(
          radius: 55,
          backgroundColor: Theme.of(context).colorScheme.primaryContainer,
          backgroundImage: _selectedImage != null
              ? MemoryImage(_selectedImageBytes!)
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
              if (picked != null) {
                final bytes = await picked.readAsBytes();
                if (mounted) setState(() { _selectedImage = picked; _selectedImageBytes = bytes; });
              }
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
      imageFile: _selectedImage,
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
