import 'package:flutter/material.dart';
import 'dart:ui'; // For ImageFilter.blur
import 'auth_service.dart';
import 'theme_selection.dart';

class ProfileScreen extends StatefulWidget {
  @override
  _ProfileScreenState createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final AuthService _authService = AuthService();
  Map<String, dynamic>? _userData;
  final TextEditingController _nameController = TextEditingController();
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    final (userData, error) = await _authService.getUserData();
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load user data: $error')),
      );
    }
    setState(() {
      _userData = userData;
      _nameController.text = userData?['displayName'] ?? '';
      _isLoading = false;
    });
  }

  Future<void> _updateName() async {
    if (_nameController.text.isNotEmpty) {
      setState(() {
        _isLoading = true;
      });
      final (success, error) = await _authService.updateDisplayName(_nameController.text);
      if (success) {
        await _loadUserData();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Name updated successfully')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update name: $error')),
        );
      }
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isSmallScreen = MediaQuery.of(context).size.width < 600;
    return Scaffold(
      backgroundColor: Color(0xFF1A1A1A), // Dark background for contrast
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        title: Text(
          "Player Profile",
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: Colors.white,
            fontSize: isSmallScreen ? 20 : 24,
          ),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: Colors.white70))
          : SafeArea(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(isSmallScreen ? 16 : 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // 3D Avatar with Animation
                    _build3DAvatar(isSmallScreen),
                    SizedBox(height: isSmallScreen ? 16 : 24),
                    Text(
                      _userData?['displayName'] ?? 'Unknown',
                      style: TextStyle(
                        fontSize: isSmallScreen ? 20 : 28,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        shadows: [
                          Shadow(
                            color: Colors.black.withOpacity(0.3),
                            offset: Offset(2, 2),
                            blurRadius: 4,
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: isSmallScreen ? 8 : 12),
                    Text(
                      _userData?['email'] ?? 'No email',
                      style: TextStyle(
                        fontSize: isSmallScreen ? 14 : 16,
                        color: Colors.white70,
                      ),
                    ),
                    SizedBox(height: isSmallScreen ? 24 : 32),
                    // Glassmorphism Card for Game Statistics
                    _buildStatsCard(isSmallScreen),
                    SizedBox(height: isSmallScreen ? 24 : 32),
                    // TextField for Updating Name
                    _buildNameTextField(isSmallScreen),
                    SizedBox(height: isSmallScreen ? 16 : 24),
                    // Glassmorphism Update Button
                    _buildUpdateButton(isSmallScreen),
                    SizedBox(height: isSmallScreen ? 16 : 24),
                    // Sign Out Button
                    _buildSignOutButton(isSmallScreen),
                  ],
                ),
              ),
            ),
    );
  }

  // 3D Avatar with Animation
  Widget _build3DAvatar(bool isSmallScreen) {
    bool isPressed = false;
    return StatefulBuilder(
      builder: (context, setState) => GestureDetector(
        onTapDown: (_) => setState(() => isPressed = true),
        onTapUp: (_) => setState(() => isPressed = false),
        onTapCancel: () => setState(() => isPressed = false),
        child: AnimatedScale(
          scale: isPressed ? 0.95 : 1.0,
          duration: Duration(milliseconds: 100),
          child: Container(
            width: isSmallScreen ? 100 : 140,
            height: isSmallScreen ? 100 : 140,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Colors.blue[700]!, Colors.blue[900]!],
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.5),
                  offset: Offset(5, 5),
                  blurRadius: 15,
                  spreadRadius: 2,
                ),
                BoxShadow(
                  color: Colors.white.withOpacity(0.2),
                  offset: Offset(-5, -5),
                  blurRadius: 15,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Center(
              child: Text(
                _userData?['displayName']?.substring(0, 1).toUpperCase() ?? 'U',
                style: TextStyle(
                  fontSize: isSmallScreen ? 40 : 60,
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  shadows: [
                    Shadow(
                      color: Colors.black.withOpacity(0.3),
                      offset: Offset(2, 2),
                      blurRadius: 4,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Glassmorphism Card for Game Statistics
  Widget _buildStatsCard(bool isSmallScreen) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: isSmallScreen ? 0 : 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(isSmallScreen ? 12 : 16),
        border: Border.all(color: Colors.white.withOpacity(0.2)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(isSmallScreen ? 12 : 16),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            padding: EdgeInsets.all(isSmallScreen ? 16 : 24),
            color: Colors.white.withOpacity(0.1),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Game Statistics',
                  style: TextStyle(
                    fontSize: isSmallScreen ? 16 : 20,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: isSmallScreen ? 12 : 16),
                _buildStatRow(
                  'Games Played',
                  _userData?['gamesPlayed']?.toString() ?? '0',
                  isSmallScreen,
                ),
                _buildStatRow(
                  'Wins',
                  _userData?['wins']?.toString() ?? '0',
                  isSmallScreen,
                ),
                _buildStatRow(
                  'Losses',
                  _userData?['losses']?.toString() ?? '0',
                  isSmallScreen,
                ),
                _buildStatRow(
                  'Win/Loss Ratio',
                  _userData?['gamesPlayed'] != null && _userData?['gamesPlayed'] > 0
                      ? (_userData?['wins'] / _userData?['gamesPlayed']).toStringAsFixed(2)
                      : '0.00',
                  isSmallScreen,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Enhanced Stat Row with Gradient Text
  Widget _buildStatRow(String label, String value, bool isSmallScreen) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: isSmallScreen ? 4 : 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: isSmallScreen ? 14 : 16,
              color: Colors.white70,
            ),
          ),
          ShaderMask(
            shaderCallback: (bounds) => LinearGradient(
              colors: [Colors.blue[400]!, Colors.blue[900]!],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ).createShader(bounds),
            child: Text(
              value,
              style: TextStyle(
                fontSize: isSmallScreen ? 14 : 16,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Glassmorphism TextField for Updating Name
  Widget _buildNameTextField(bool isSmallScreen) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(isSmallScreen ? 10 : 12),
        border: Border.all(color: Colors.white.withOpacity(0.2)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(isSmallScreen ? 10 : 12),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            color: Colors.white.withOpacity(0.1),
            child: TextField(
              controller: _nameController,
              style: TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: 'Update Display Name',
                labelStyle: TextStyle(color: Colors.white70),
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: isSmallScreen ? 12 : 16,
                  vertical: isSmallScreen ? 10 : 12,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Glassmorphism Update Button with Animation
  Widget _buildUpdateButton(bool isSmallScreen) {
    bool isPressed = false;
    return StatefulBuilder(
      builder: (context, setState) => GestureDetector(
        onTapDown: (_) => setState(() => isPressed = true),
        onTapUp: (_) {
          setState(() => isPressed = false);
          _updateName();
        },
        onTapCancel: () => setState(() => isPressed = false),
        child: AnimatedScale(
          scale: isPressed ? 0.95 : 1.0,
          duration: Duration(milliseconds: 100),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: isSmallScreen ? 24 : 32,
              vertical: isSmallScreen ? 12 : 16,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(isSmallScreen ? 10 : 12),
              border: Border.all(color: Colors.white.withOpacity(0.2)),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Colors.blue[700]!.withOpacity(0.3), Colors.blue[900]!.withOpacity(0.3)],
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.3),
                  offset: Offset(3, 3),
                  blurRadius: 5,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(isSmallScreen ? 10 : 12),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: Text(
                  'Update Name',
                  style: TextStyle(
                    fontSize: isSmallScreen ? 14 : 16,
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Sign Out Button with Animation
  Widget _buildSignOutButton(bool isSmallScreen) {
    bool isPressed = false;
    return StatefulBuilder(
      builder: (context, setState) => GestureDetector(
        onTapDown: (_) => setState(() => isPressed = true),
        onTapUp: (_) {
          setState(() => isPressed = false);
          _authService.signOut().then((_) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => ThemeAndTimerSelection()),
            );
          });
        },
        onTapCancel: () => setState(() => isPressed = false),
        child: AnimatedScale(
          scale: isPressed ? 0.95 : 1.0,
          duration: Duration(milliseconds: 100),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: isSmallScreen ? 24 : 32,
              vertical: isSmallScreen ? 12 : 16,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(isSmallScreen ? 10 : 12),
              border: Border.all(color: Colors.white.withOpacity(0.2)),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Colors.red[700]!.withOpacity(0.3), Colors.red[900]!.withOpacity(0.3)],
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.3),
                  offset: Offset(3, 3),
                  blurRadius: 5,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(isSmallScreen ? 10 : 12),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: Text(
                  'Sign Out',
                  style: TextStyle(
                    fontSize: isSmallScreen ? 14 : 16,
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}