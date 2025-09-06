import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'chess_board.dart';

class LobbyScreen extends StatefulWidget {
  final String theme;
  final int timePerMove;
  final Color? customLightColor;
  final Color? customDarkColor;

  const LobbyScreen({
    super.key,
    required this.theme,
    required this.timePerMove,
    this.customLightColor,
    this.customDarkColor,
  });

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;
  User? _currentUser;
  String? _createdGameId;
  StreamSubscription<DocumentSnapshot>? _gameListener;

  Color get _effectiveLightColor => widget.customLightColor ?? Colors.white;
  Color get _effectiveDarkColor => widget.customDarkColor ?? Colors.black;

  @override
  void initState() {
    super.initState();
    _currentUser = _auth.currentUser;
    print(
        "LobbyScreen initialized with timePerMove: ${widget.timePerMove}, user: ${_currentUser?.uid ?? 'not signed in'}");
    _cleanupOldGames();
  }

  Future<void> _createGame() async {
    if (_currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please sign in to create a game"),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    try {
      // Initialize the board with the starting position
      List<Map<String, dynamic>> initialBoard = [];
      const pieceOrder = ['r', 'n', 'b', 'q', 'k', 'b', 'n', 'r'];
      for (int i = 0; i < 8; i++) {
        initialBoard.add({
          'row': 1,
          'col': i,
          'name': 'p',
          'color': 'black',
        }); // Black pawns
        initialBoard.add({
          'row': 6,
          'col': i,
          'name': 'p',
          'color': 'white',
        }); // White pawns
        initialBoard.add({
          'row': 0,
          'col': i,
          'name': pieceOrder[i],
          'color': 'black',
        }); // Black pieces
        initialBoard.add({
          'row': 7,
          'col': i,
          'name': pieceOrder[i],
          'color': 'white',
        }); // White pieces
      }

      final gameRef = await _firestore.collection('games').add({
        'player1': _currentUser!.uid,
        'player2': null,
        'status': 'waiting',
        'timeSetting': widget.timePerMove,
        'board': initialBoard, // Set the initial board state
        'turn': 'white',
        'whiteTimeLeft': widget.timePerMove,
        'blackTimeLeft': widget.timePerMove,
        'whiteCaptured': [],
        'blackCaptured': [],
        'lastMove': [],
        'castling': {
          'whiteKingMoved': false,
          'whiteRookA1Moved': false,
          'whiteRookH1Moved': false,
          'blackKingMoved': false,
          'blackRookA8Moved': false,
          'blackRookH8Moved': false,
        },
        'enPassantTarget': [],
        'halfmoveClock': 0,
        'fullmoveNumber': 1,
        'positionHistory': [],
        'createdAt': FieldValue.serverTimestamp(),
      });
      setState(() {
        _createdGameId = gameRef.id;
      });
      print(
          "Created game ID: ${gameRef.id} with timeSetting: ${widget.timePerMove}");
      _listenForOpponent(gameRef.id);
    } catch (e) {
      setState(() {
        _createdGameId = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to create game: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  void _listenForOpponent(String gameId) {
    _gameListener?.cancel();
    final gameRef = _firestore.collection('games').doc(gameId);
    _gameListener = gameRef.snapshots().listen((snapshot) {
      if (!snapshot.exists || !mounted) {
        _gameListener?.cancel();
        setState(() {
          _createdGameId = null;
        });
        return;
      }
      final data = snapshot.data() as Map<String, dynamic>;
      if (data['player2'] != null && data['status'] == 'active') {
        _gameListener?.cancel();
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => ChessBoardScreen(
              theme: widget.theme,
              timePerMove: widget.timePerMove,
              mode: 'online',
              gameId: gameRef.id,
              playerColor: 'white',
              customLightColor: _effectiveLightColor,
              customDarkColor: _effectiveDarkColor,
            ),
          ),
        );
        print("Opponent joined, starting game: $gameId");
      }
    }, onError: (error) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error monitoring game: $error')),
      );
      setState(() {
        _createdGameId = null;
      });
    });
  }

  Future<void> _joinGame(String gameId) async {
    if (_currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please sign in to join a game"),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    try {
      final gameRef = _firestore.collection('games').doc(gameId);
      await _firestore.runTransaction((transaction) async {
        final snapshot = await transaction.get(gameRef);
        if (!snapshot.exists ||
            snapshot.data()?['player2'] != null ||
            snapshot.data()?['status'] != 'waiting') {
          throw Exception("Game is not joinable");
        }
        transaction.update(gameRef, {
          'player2': _currentUser!.uid,
          'status': 'active',
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => ChessBoardScreen(
            theme: widget.theme,
            timePerMove: widget.timePerMove,
            mode: 'online',
            gameId: gameId,
            playerColor: 'black',
            customLightColor: _effectiveLightColor,
            customDarkColor: _effectiveDarkColor,
          ),
        ),
      );
      print("Joined game: $gameId");
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to join game: $e')),
      );
    }
  }

  void _cancelGame() {
    if (_createdGameId != null) {
      _firestore.collection('games').doc(_createdGameId).update({
        'player1': null,
        'status': 'cancelled',
      });
      _gameListener?.cancel();
      setState(() {
        _createdGameId = null;
      });
      print("Cancelled game: $_createdGameId");
    }
  }

  Future<void> _cleanupOldGames() async {
    if (_currentUser == null) return;

    final tenMinutesAgo = DateTime.now().subtract(Duration(minutes: 10));
    final querySnapshot = await _firestore
        .collection('games')
        .where('status', isEqualTo: 'waiting')
        .where('createdAt', isLessThan: tenMinutesAgo)
        .get();

    for (var doc in querySnapshot.docs) {
      final data = doc.data() as Map<String, dynamic>;
      final player1 = data['player1'] as String?;
      final player2 = data['player2'] as String?;
      if (player1 == _currentUser!.uid || player2 == _currentUser!.uid) {
        await doc.reference.delete();
        print(
            "Deleted old game ${doc.id} created by or joined by current user.");
      }
    }
  }

  @override
  void dispose() {
    _gameListener?.cancel();
    if (_createdGameId != null) {
      _firestore.collection('games').doc(_createdGameId).update({
        'player1': null,
        'status': 'cancelled',
      });
      print("Disposed and cancelled game: $_createdGameId");
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isSmallScreen = MediaQuery.of(context).size.width < 600;

    return Scaffold(
      backgroundColor: Color(0xFFF5F7FA),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        title: Text(
          "Online Lobby",
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: Colors.black87,
            fontSize: isSmallScreen ? 20 : 24,
          ),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: Colors.black87),
          onPressed: () {
            _cancelGame();
            Navigator.pop(context);
          },
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(height: isSmallScreen ? 20 : 30),
              if (_currentUser == null) ...[
                Text(
                  "Please sign in to play online",
                  style: TextStyle(
                    fontSize: isSmallScreen ? 16 : 18,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
              ] else if (_createdGameId == null) ...[
                GestureDetector(
                  onTap: _createGame,
                  child: AnimatedContainer(
                    duration: Duration(milliseconds: 200),
                    padding: EdgeInsets.symmetric(
                      horizontal: isSmallScreen ? 32 : 40,
                      vertical: isSmallScreen ? 12 : 16,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.green[100],
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          offset: Offset(5, 5),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: Text(
                      "Create Game",
                      style: TextStyle(
                        fontSize: isSmallScreen ? 16 : 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.green[800],
                      ),
                    ),
                  ),
                ),
              ] else ...[
                CircularProgressIndicator(color: Colors.black54),
                SizedBox(height: isSmallScreen ? 16 : 20),
                Text(
                  "Waiting for an opponent to join your game...",
                  style: TextStyle(
                    fontSize: isSmallScreen ? 16 : 18,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: isSmallScreen ? 16 : 20),
                GestureDetector(
                  onTap: _cancelGame,
                  child: AnimatedContainer(
                    duration: Duration(milliseconds: 200),
                    padding: EdgeInsets.symmetric(
                      horizontal: isSmallScreen ? 32 : 40,
                      vertical: isSmallScreen ? 12 : 16,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red[100],
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          offset: Offset(5, 5),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: Text(
                      "Cancel Matchmaking",
                      style: TextStyle(
                        fontSize: isSmallScreen ? 16 : 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.red[800],
                      ),
                    ),
                  ),
                ),
              ],
              SizedBox(height: isSmallScreen ? 20 : 30),
              Container(
                margin:
                    EdgeInsets.symmetric(horizontal: isSmallScreen ? 16 : 20),
                padding: EdgeInsets.all(isSmallScreen ? 12 : 16),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.3),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 20,
                      spreadRadius: 5,
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Text(
                      "Available Games",
                      style: TextStyle(
                        fontSize: isSmallScreen ? 18 : 20,
                        fontWeight: FontWeight.w700,
                        color: Colors.black87,
                      ),
                    ),
                    SizedBox(height: isSmallScreen ? 8 : 10),
                    StreamBuilder<QuerySnapshot>(
                      stream: _firestore
                          .collection('games')
                          .where('status', isEqualTo: 'waiting')
                          .where('createdAt',
                              isGreaterThanOrEqualTo:
                                  DateTime.now().subtract(Duration(minutes: 5)))
                          .snapshots(),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return Padding(
                            padding: const EdgeInsets.all(20.0),
                            child: Center(
                              child: CircularProgressIndicator(
                                color: Colors.black54,
                              ),
                            ),
                          );
                        }
                        if (snapshot.hasError || !snapshot.hasData) {
                          return Padding(
                            padding: const EdgeInsets.all(20.0),
                            child: Center(
                              child: Text(
                                "Error loading games: ${snapshot.error}",
                                style: TextStyle(
                                  fontSize: isSmallScreen ? 14 : 16,
                                  color: Colors.redAccent,
                                ),
                              ),
                            ),
                          );
                        }
                        final games = snapshot.data!.docs.where((game) {
                          final player1 = game['player1'] as String?;
                          return player1 != _currentUser?.uid;
                        }).toList();
                        if (games.isEmpty) {
                          return Padding(
                            padding: const EdgeInsets.all(20.0),
                            child: Center(
                              child: Text(
                                "No games available",
                                style: TextStyle(
                                  fontSize: isSmallScreen ? 14 : 16,
                                  color: Colors.black54,
                                ),
                              ),
                            ),
                          );
                        }
                        return ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight: MediaQuery.of(context).size.height * 0.5,
                          ),
                          child: ListView.builder(
                            shrinkWrap: true,
                            itemCount: games.length,
                            itemBuilder: (context, index) {
                              final game = games[index];
                              return Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 8),
                                child: Container(
                                  padding:
                                      EdgeInsets.all(isSmallScreen ? 10 : 12),
                                  decoration: BoxDecoration(
                                    color: Color(0xFFECEFF1),
                                    borderRadius: BorderRadius.circular(16),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.05),
                                        offset: Offset(3, 3),
                                        blurRadius: 5,
                                      ),
                                      BoxShadow(
                                        color: Colors.white.withOpacity(0.7),
                                        offset: Offset(-3, -3),
                                        blurRadius: 5,
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            "Game ${game.id.substring(0, 8)}...",
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: isSmallScreen ? 14 : 16,
                                              color: Colors.black87,
                                            ),
                                          ),
                                          SizedBox(height: 4),
                                          Text(
                                            "Waiting for opponent...",
                                            style: TextStyle(
                                              fontSize: isSmallScreen ? 12 : 14,
                                              color: Colors.black54,
                                            ),
                                          ),
                                        ],
                                      ),
                                      GestureDetector(
                                        onTap: () => _joinGame(game.id),
                                        child: Container(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: isSmallScreen ? 12 : 16,
                                            vertical: isSmallScreen ? 6 : 8,
                                          ),
                                          decoration: BoxDecoration(
                                            color:
                                                Colors.green.withOpacity(0.1),
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            border: Border.all(
                                              color:
                                                  Colors.green.withOpacity(0.3),
                                            ),
                                          ),
                                          child: Text(
                                            "Join",
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              color: Colors.green[800],
                                              fontSize: isSmallScreen ? 12 : 14,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              SizedBox(height: isSmallScreen ? 16 : 20),
            ],
          ),
        ),
      ),
    );
  }
}
