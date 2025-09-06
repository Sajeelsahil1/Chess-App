import 'dart:ui';
import 'package:flutter/material.dart';
import 'chess_board.dart';
import 'lobby_screen.dart';
import 'theme_selection.dart';

class ModeSelectionScreen extends StatelessWidget {
  final String theme;
  final int timePerMove;
  final Color? customLightColor;
  final Color? customDarkColor;

  ModeSelectionScreen({
    required this.theme,
    required this.timePerMove,
    this.customLightColor,
    this.customDarkColor,
  });

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final isSmallScreen = screenSize.width < 600 || screenSize.height < 700;
    final safePadding = MediaQuery.of(context).padding;

    return Scaffold(
      body: Stack(
        children: [
          // Background checkered pattern
          Container(
            decoration: BoxDecoration(
              image: DecorationImage(
                image: AssetImage('assets/chessboard_pattern.png'),
                repeat: ImageRepeat.repeat,
                opacity: 0.2,
              ),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF121212),
                  Color(0xFF2C2C2C),
                ],
              ),
            ),
          ),
          // Back button
          Positioned(
            top: safePadding.top + 12,
            left: 12,
            child: IconButton(
              icon: Icon(Icons.arrow_back_rounded, color: Colors.white, size: 28),
              onPressed: () {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => ThemeAndTimerSelection()),
                );
              },
              tooltip: 'Back to Setup',
            ),
          ),
          // Glassmorphic center panel
          Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Container(
                  width: isSmallScreen ? 280 : 360,
                  padding: EdgeInsets.symmetric(
                    vertical: isSmallScreen ? 24 : 40,
                    horizontal: isSmallScreen ? 16 : 24,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.07),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.15),
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.25),
                        blurRadius: 20,
                        offset: Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        "Select Game Mode",
                        style: TextStyle(
                          fontSize: isSmallScreen ? 18 : 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          shadows: [
                            Shadow(
                              color: Colors.black.withOpacity(0.4),
                              offset: Offset(1, 2),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: isSmallScreen ? 16 : 24),
                      _ModeButton(
                        label: "Local Two-Player",
                        icon: Icons.people,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ChessBoardScreen(
                              theme: theme,
                              timePerMove: timePerMove,
                              mode: 'local',
                              customLightColor: customLightColor,
                              customDarkColor: customDarkColor,
                            ),
                          ),
                        ),
                        isSmallScreen: isSmallScreen,
                      ),
                      SizedBox(height: 16),
                      _ModeButton(
                        label: "Play vs AI",
                        icon: Icons.smart_toy,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ChessBoardScreen(
                              theme: theme,
                              timePerMove: timePerMove,
                              mode: 'ai',
                              customLightColor: customLightColor,
                              customDarkColor: customDarkColor,
                            ),
                          ),
                        ),
                        isSmallScreen: isSmallScreen,
                      ),
                      SizedBox(height: 16),
                      _ModeButton(
                        label: "Online Multiplayer",
                        icon: Icons.public,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => LobbyScreen(
                              theme: theme,
                              timePerMove: timePerMove,
                              customLightColor: customLightColor,
                              customDarkColor: customDarkColor,
                            ),
                          ),
                        ),
                        isSmallScreen: isSmallScreen,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeButton extends StatefulWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool isSmallScreen;

  const _ModeButton({
    required this.label,
    required this.icon,
    required this.onTap,
    required this.isSmallScreen,
  });

  @override
  __ModeButtonState createState() => __ModeButtonState();
}

class __ModeButtonState extends State<_ModeButton> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 150),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _controller.forward(),
      onTapUp: (_) {
        _controller.reverse();
        widget.onTap();
      },
      onTapCancel: () => _controller.reverse(),
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            vertical: widget.isSmallScreen ? 10 : 14,
          ),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Colors.white.withOpacity(0.2),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.4),
                blurRadius: 6,
                offset: Offset(2, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(widget.icon, color: Colors.white70, size: widget.isSmallScreen ? 18 : 22),
              SizedBox(width: 10),
              Text(
                widget.label,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: widget.isSmallScreen ? 14 : 16,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
