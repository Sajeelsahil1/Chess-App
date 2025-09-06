import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'mode_selection.dart';

class ThemeAndTimerSelection extends StatefulWidget {
  @override
  _ThemeAndTimerSelectionState createState() => _ThemeAndTimerSelectionState();
}

class _ThemeAndTimerSelectionState extends State<ThemeAndTimerSelection> {
  String selectedLevel = 'Beginner';
  String selectedTheme = 'Classic';
  Color customLightColor = Color(0xFFF0D9B5);
  Color customDarkColor = Color(0xFFB58863);

  final levels = [
    {'name': 'Beginner', 'time': 15 * 60}, // 15 minutes
    {'name': 'Intermediate', 'time': 10 * 60}, // 10 minutes
    {'name': 'Master', 'time': 5 * 60}, // 5 minutes
  ];
  final themes = ['Classic', 'Custom'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screenSize = MediaQuery.of(context).size;
    final isSmallScreen = screenSize.width < 600 || screenSize.height < 700;
    final safePadding = MediaQuery.of(context).padding;
    final padding = EdgeInsets.symmetric(
      horizontal: isSmallScreen ? 12.0 : 24.0,
      vertical: isSmallScreen ? 12.0 : 32.0,
    );

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.blue[50]!, Colors.blue[100]!],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: padding.copyWith(top: padding.top + safePadding.top),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: isSmallScreen ? 300 : 600,
                  minHeight: screenSize.height - safePadding.top - safePadding.bottom - padding.top - padding.bottom,
                ),
                child: Card(
                  elevation: 8,
                  shadowColor: Colors.black.withOpacity(0.2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(isSmallScreen ? 16 : 24),
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(isSmallScreen ? 16 : 24),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.white.withOpacity(0.8),
                          offset: Offset(-6, -6),
                          blurRadius: isSmallScreen ? 12 : 16,
                        ),
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          offset: Offset(6, 6),
                          blurRadius: isSmallScreen ? 12 : 16,
                        ),
                      ],
                    ),
                    padding: EdgeInsets.all(isSmallScreen ? 16.0 : 32.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.games_rounded,
                              color: Colors.blue[700],
                              size: isSmallScreen ? 20 : 28,
                            ),
                            SizedBox(width: isSmallScreen ? 4 : 8),
                            Expanded(
                              child: Text(
                                "Setup Your Chess Game",
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontSize: isSmallScreen ? 18 : 28,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: isSmallScreen ? 16 : 32),
                        _buildDropdown<String>(
                          context: context,
                          label: 'Player Level',
                          value: selectedLevel,
                          items: levels.map((l) => l['name'] as String).toList(),
                          onChanged: (val) => setState(() => selectedLevel = val!),
                          itemBuilder: (level) => Row(
                            children: [
                              Icon(
                                Icons.timer,
                                size: isSmallScreen ? 16 : 20,
                                color: Colors.blue[700],
                              ),
                              SizedBox(width: isSmallScreen ? 4 : 8),
                              Text('$level (${(levels.firstWhere((l) => l['name'] == level, orElse: () => {'time': 0})['time'] as int) ~/ 60} min)'),
                            ],
                          ),
                          isSmallScreen: isSmallScreen,
                        ),
                        SizedBox(height: isSmallScreen ? 12 : 24),
                        _buildDropdown<String>(
                          context: context,
                          label: 'Board Theme',
                          value: selectedTheme,
                          items: themes,
                          onChanged: (val) => setState(() => selectedTheme = val!),
                          itemBuilder: (theme) => Row(
                            children: [
                              Icon(
                                Icons.brush,
                                size: isSmallScreen ? 16 : 20,
                                color: Colors.blue[700],
                              ),
                              SizedBox(width: isSmallScreen ? 4 : 8),
                              Text(theme),
                            ],
                          ),
                          isSmallScreen: isSmallScreen,
                        ),
                        if (selectedTheme == 'Custom') ...[
                          SizedBox(height: isSmallScreen ? 12 : 24),
                          _buildColorPicker(
                            label: 'Light Square Color',
                            color: customLightColor,
                            onColorChanged: (color) => setState(() => customLightColor = color),
                            isSmallScreen: isSmallScreen,
                          ),
                          SizedBox(height: isSmallScreen ? 12 : 24),
                          _buildColorPicker(
                            label: 'Dark Square Color',
                            color: customDarkColor,
                            onColorChanged: (color) => setState(() => customDarkColor = color),
                            isSmallScreen: isSmallScreen,
                          ),
                        ],
                        SizedBox(height: isSmallScreen ? 20 : 40),
                        Center(
                          child: _CustomButton(
                            label: "Start Game",
                            onTap: () {
                              Navigator.pushReplacement(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ModeSelectionScreen(
                                    theme: selectedTheme == 'Classic' ? 'Wood' : 'Custom',
                                    timePerMove: levels.firstWhere((l) => l['name'] == selectedLevel)['time'] as int,
                                    customLightColor: selectedTheme == 'Custom' ? customLightColor : null,
                                    customDarkColor: selectedTheme == 'Custom' ? customDarkColor : null,
                                  ),
                                ),
                              );
                            },
                            isSmallScreen: isSmallScreen,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDropdown<T>({
    required BuildContext context,
    required String label,
    required T value,
    required List<T> items,
    required void Function(T?) onChanged,
    required Widget Function(T) itemBuilder,
    required bool isSmallScreen,
  }) {
    return AnimatedContainer(
      duration: Duration(milliseconds: 300),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(isSmallScreen ? 10 : 16),
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: isSmallScreen ? 6 : 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: DropdownButtonFormField<T>(
        value: value,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(isSmallScreen ? 10 : 16),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(isSmallScreen ? 10 : 16),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(isSmallScreen ? 10 : 16),
            borderSide: BorderSide(color: Colors.blue[700]!, width: 2),
          ),
          contentPadding: EdgeInsets.symmetric(
            horizontal: isSmallScreen ? 12 : 20,
            vertical: isSmallScreen ? 10 : 18,
          ),
          labelStyle: TextStyle(
            color: Colors.black54,
            fontWeight: FontWeight.w500,
            fontSize: isSmallScreen ? 12 : 16,
          ),
        ),
        items: items
            .map((item) => DropdownMenuItem<T>(
                  value: item,
                  child: itemBuilder(item),
                ))
            .toList(),
        onChanged: onChanged,
        dropdownColor: Colors.white,
        style: TextStyle(
          color: Colors.black87,
          fontSize: isSmallScreen ? 12 : 16,
          fontWeight: FontWeight.w500,
        ),
        icon: AnimatedContainer(
          duration: Duration(milliseconds: 200),
          child: Icon(
            Icons.arrow_drop_down_rounded,
            color: Colors.blue[700],
            size: isSmallScreen ? 20 : 28,
          ),
        ),
        menuMaxHeight: 300,
        borderRadius: BorderRadius.circular(isSmallScreen ? 10 : 16),
      ),
    );
  }

  Widget _buildColorPicker({
    required String label,
    required Color color,
    required void Function(Color) onColorChanged,
    required bool isSmallScreen,
  }) {
    return GestureDetector(
      onTap: () {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(label),
            content: SingleChildScrollView(
              child: BlockPicker(
                pickerColor: color,
                onColorChanged: onColorChanged,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text('OK'),
              ),
            ],
          ),
        );
      },
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: isSmallScreen ? 12 : 20,
          vertical: isSmallScreen ? 10 : 18,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(isSmallScreen ? 10 : 16),
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: isSmallScreen ? 6 : 10,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: isSmallScreen ? 24 : 32,
              height: isSmallScreen ? 24 : 32,
              decoration: BoxDecoration(
                color: color,
                border: Border.all(color: Colors.black54),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            SizedBox(width: isSmallScreen ? 8 : 12),
            Text(
              label,
              style: TextStyle(
                color: Colors.black87,
                fontSize: isSmallScreen ? 12 : 16,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomButton extends StatefulWidget {
  final String label;
  final VoidCallback onTap;
  final bool isSmallScreen;

  const _CustomButton({
    required this.label,
    required this.onTap,
    required this.isSmallScreen,
  });

  @override
  __CustomButtonState createState() => __CustomButtonState();
}

class __CustomButtonState extends State<_CustomButton> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  bool _isTapped = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 200),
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
      onTapDown: (_) {
        setState(() {
          _isTapped = true;
        });
        _controller.forward();
      },
      onTapUp: (_) {
        setState(() {
          _isTapped = false;
        });
        _controller.reverse();
        widget.onTap();
      },
      onTapCancel: () {
        setState(() {
          _isTapped = false;
        });
        _controller.reverse();
      },
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: Container(
          width: widget.isSmallScreen ? 180 : 240,
          padding: EdgeInsets.symmetric(
            horizontal: widget.isSmallScreen ? 16 : 40,
            vertical: widget.isSmallScreen ? 10 : 20,
          ),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: _isTapped
                  ? [Colors.blue[800]!, Colors.blue[900]!]
                  : [Colors.blue[700]!, Colors.blue[800]!],
            ),
            borderRadius: BorderRadius.circular(widget.isSmallScreen ? 10 : 16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.4),
                offset: Offset(4, 4),
                blurRadius: widget.isSmallScreen ? 6 : 10,
              ),
              BoxShadow(
                color: Colors.white.withOpacity(0.1),
                offset: Offset(-4, -4),
                blurRadius: widget.isSmallScreen ? 6 : 10,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.play_arrow,
                color: Colors.white,
                size: widget.isSmallScreen ? 16 : 24,
              ),
              SizedBox(width: widget.isSmallScreen ? 4 : 8),
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: widget.isSmallScreen ? 14 : 18,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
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