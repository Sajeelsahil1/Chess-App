import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class InviteFriendScreen extends StatelessWidget {
  final String gameId;

  InviteFriendScreen({required this.gameId});

  Future<void> _shareInviteLink(BuildContext context) async {
    final inviteUrl = 'https://yourapp.com/join/$gameId';
    try {
      await launchUrl(
        Uri.parse(inviteUrl),
        mode: LaunchMode.externalApplication,
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to share invite link: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSmallScreen = MediaQuery.of(context).size.width < 600;
    final inviteUrl = 'https://yourapp.com/join/$gameId';

    return Scaffold(
      backgroundColor: Color(0xFFF5F7FA),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        title: Text(
          "Invite a Friend",
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: Colors.black87,
            fontSize: isSmallScreen ? 20 : 24,
          ),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(isSmallScreen ? 16 : 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.share,
                  size: isSmallScreen ? 40 : 60,
                  color: Colors.blue[700],
                ),
                SizedBox(height: isSmallScreen ? 16 : 24),
                Text(
                  "Invite a Friend to Join Your Game",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: isSmallScreen ? 18 : 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: isSmallScreen ? 12 : 16),
                Text(
                  "Share this link with your friend to join the game:",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: isSmallScreen ? 14 : 16,
                    color: Colors.black54,
                  ),
                ),
                SizedBox(height: isSmallScreen ? 16 : 24),
                SelectableText(
                  inviteUrl,
                  style: TextStyle(
                    fontSize: isSmallScreen ? 14 : 16,
                    color: Colors.blue[700],
                    decoration: TextDecoration.underline,
                  ),
                ),
                SizedBox(height: isSmallScreen ? 24 : 32),
                ElevatedButton(
                  onPressed: () => _shareInviteLink(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue[700],
                    padding: EdgeInsets.symmetric(
                      horizontal: isSmallScreen ? 24 : 32,
                      vertical: isSmallScreen ? 12 : 16,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(isSmallScreen ? 10 : 12),
                    ),
                  ),
                  child: Text(
                    'Share Invite Link',
                    style: TextStyle(
                      fontSize: isSmallScreen ? 14 : 16,
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}