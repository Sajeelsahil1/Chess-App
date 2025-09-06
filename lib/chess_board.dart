// chess_board.dart: Core game screen for the chess app, handling board rendering, move logic, and game modes
import 'package:flutter/material.dart';
import 'dart:async';
import 'theme_selection.dart';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'sound_manager.dart';
import 'profile_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';

// Piece class to represent a chess piece with name and color
class Piece {
  final String name; // e.g., 'p' for pawn, 'r' for rook
  final String color; // 'white' or 'black'

  Piece(this.name, this.color);

  // Asset path for piece image
  String get asset => 'assets/${color[0]}$name.png';

  // Convert piece to map for Firestore storage
  Map<String, dynamic> toMap() => {'name': name, 'color': color};

  // Create piece from Firestore map
  static Piece? fromMap(Map<String, dynamic>? map) {
    if (map == null) return null;
    return Piece(map['name'], map['color']);
  }
}

// Main chess board screen widget
class ChessBoardScreen extends StatefulWidget {
  final String theme; // Board theme (e.g., 'Light', 'Dark', 'Wood', 'Custom')
  final int timePerMove; // Time per move in seconds
  final String mode; // Game mode: 'local', 'ai', 'online'
  final String? gameId; // Firestore game ID for online mode
  final String?
      playerColor; // Player's color in online mode ('white' or 'black')
  final Color? customLightColor; // Custom light square color
  final Color? customDarkColor; // Custom dark square color

  ChessBoardScreen({
    required this.theme,
    required this.timePerMove,
    this.mode = 'local',
    this.gameId,
    this.playerColor,
    this.customLightColor,
    this.customDarkColor,
  });

  @override
  _ChessBoardScreenState createState() => _ChessBoardScreenState();
}

// State class for ChessBoardScreen
class _ChessBoardScreenState extends State<ChessBoardScreen> {
  static const int boardSize = 8; // Standard 8x8 chess board
  // Board state: 2D list of pieces (null for empty squares)
  List<List<Piece?>> board =
      List.generate(boardSize, (_) => List.filled(boardSize, null));
  List<Map<String, dynamic>> moveStack = []; // Stack to track moves for undo
  List<Color> lightDarkColors = [
    Colors.brown[200]!,
    Colors.brown[400]!
  ]; // Default square colors
  int whiteTimeLeft = 0; // White player's remaining time
  int blackTimeLeft = 0; // Black player's remaining time
  String turn = 'white'; // Current turn ('white' or 'black')
  Timer? timer; // Timer for move time limits
  int? selectedRow, selectedCol; // Currently selected square
  List<List<int>> lastMove = []; // Last move for highlighting
  List<Piece> whiteCaptured = []; // White pieces captured by black
  List<Piece> blackCaptured = []; // Black pieces captured by white
  final FirebaseFirestore _firestore =
      FirebaseFirestore.instance; // Firestore instance
  StreamSubscription<DocumentSnapshot>?
      _gameStreamSubscription; // Online game state listener
  bool _isGameActive = true; // Flag to track if game is ongoing
  List<List<int>> possibleMoves = []; // List of valid moves for selected piece
  bool _isInitialSyncComplete = false; // Flag to track initial game sync

  // Castling flags
  bool whiteKingMoved = false;
  bool whiteRookA1Moved = false;
  bool whiteRookH1Moved = false;
  bool blackKingMoved = false;
  bool blackRookA8Moved = false;
  bool blackRookH8Moved = false;

  // En passant target square
  List<int> enPassantTarget = [];

  // Draw condition tracking
  int halfmoveClock = 0; // Moves since last pawn move or capture
  int fullmoveNumber = 1; // Full move number (increments after black's move)
  List<String> positionHistory =
      []; // History of board positions for threefold repetition

  @override
  void initState() {
    super.initState();
    // Initialize board colors based on theme
    _setThemeColors();
    // Play game start sound
    SoundManager().playGameStart();
    if (widget.mode == 'online') {
      // Set up online game with Firestore
      _initOnlineGame();
    } else {
      // Initialize local or AI game
      _initBoard();
      whiteTimeLeft = widget.timePerMove;
      blackTimeLeft = widget.timePerMove;
      // Record initial position for draw detection
      _updatePositionHistory();
      // Start move timer
      _startTimer();
      if (widget.mode == 'ai' && turn == 'black') {
        // AI makes first move if playing as black
        _makeAIMove();
      }
    }
  }

  // Set board square colors based on selected theme
  void _setThemeColors() {
    if (widget.theme == 'Custom' &&
        widget.customLightColor != null &&
        widget.customDarkColor != null) {
      lightDarkColors = [widget.customLightColor!, widget.customDarkColor!];
    } else {
      switch (widget.theme) {
        case 'Light':
          lightDarkColors = [
            Color(0xFFEEEED2),
            Color(0xFF769656)
          ]; // Light green theme
          break;
        case 'Dark':
          lightDarkColors = [
            Color(0xFF2E2E2E),
            Color(0xFF1A1A1A)
          ]; // Dark theme
          break;
        case 'Wood':
        default:
          lightDarkColors = [
            Color(0xFFF0D9B5),
            Color(0xFFB58863)
          ]; // Wood theme
      }
    }
  }

  // Initialize the chess board with starting position
  void _initBoard() {
    final pieceOrder = ['r', 'n', 'b', 'q', 'k', 'b', 'n', 'r'];
    for (int i = 0; i < boardSize; i++) {
      board[1][i] = Piece('p', 'black'); // Black pawns
      board[6][i] = Piece('p', 'white'); // White pawns
      board[0][i] = Piece(pieceOrder[i], 'black'); // Black pieces
      board[7][i] = Piece(pieceOrder[i], 'white'); // White pieces
    }
  }

  // Set up online game with Firestore listener
  void _initOnlineGame() {
    if (widget.gameId == null || widget.playerColor == null) return;

    _gameStreamSubscription = _firestore
        .collection('games')
        .doc(widget.gameId)
        .snapshots()
        .listen((snapshot) {
      if (!snapshot.exists || !_isGameActive) {
        _handleOpponentDisconnected();
        return;
      }

      final data = snapshot.data() as Map<String, dynamic>;

      // Check if both players are active
      if (data['player1'] != null &&
          data['player2'] != null &&
          data['status'] == 'active') {
        final previousTurn = turn; // Track previous turn to detect changes
        final previousBoardHash = _getBoardHash(); // Track previous board state

        setState(() {
          _isInitialSyncComplete = true;

          // Rebuild board from Firestore data
          board = List.generate(boardSize, (_) => List.filled(boardSize, null));
          final List<dynamic> boardData = List.from(data['board']);
          if (boardData.isEmpty && widget.playerColor == 'white') {
            _initBoard();
            _syncGameState();
          } else {
            for (var pieceData in boardData) {
              final row = pieceData['row'] as int;
              final col = pieceData['col'] as int;
              final piece = Piece.fromMap({
                'name': pieceData['name'],
                'color': pieceData['color'],
              });
              board[row][col] = piece;
            }
          }

          turn = data['turn'];
          whiteTimeLeft = data['whiteTimeLeft'] ?? widget.timePerMove;
          blackTimeLeft = data['blackTimeLeft'] ?? widget.timePerMove;
          whiteCaptured = (data['whiteCaptured'] as List<dynamic>)
              .map((item) => Piece.fromMap(item)!)
              .toList();
          blackCaptured = (data['blackCaptured'] as List<dynamic>)
              .map((item) => Piece.fromMap(item)!)
              .toList();
          final List<dynamic> lastMoveData = data['lastMove'] as List<dynamic>;
          lastMove = lastMoveData.isNotEmpty
              ? [
                  [lastMoveData[0], lastMoveData[1]],
                  [lastMoveData[2], lastMoveData[3]],
                ]
              : [];
          final castlingData = data['castling'] ?? {};
          whiteKingMoved = castlingData['whiteKingMoved'] ?? false;
          whiteRookA1Moved = castlingData['whiteRookA1Moved'] ?? false;
          whiteRookH1Moved = castlingData['whiteRookH1Moved'] ?? false;
          blackKingMoved = castlingData['blackKingMoved'] ?? false;
          blackRookA8Moved = castlingData['blackRookA8Moved'] ?? false;
          blackRookH8Moved = castlingData['blackRookH8Moved'] ?? false;
          enPassantTarget = List<int>.from(data['enPassantTarget'] ?? []);
          halfmoveClock = data['halfmoveClock'] ?? 0;
          fullmoveNumber = data['fullmoveNumber'] ?? 1;
          positionHistory = List<String>.from(data['positionHistory'] ?? []);

          // Start or stop timer based on turn
          if (turn == widget.playerColor && _isGameActive) {
            _startTimer();
          } else {
            _stopTimer();
          }

          if (data['status'] == 'finished') {
            _isGameActive = false;
            _stopTimer();
            _checkGameEnd();
          }
        });

        // Force UI update if turn or board state changed
        final currentBoardHash = _getBoardHash();
        if (turn != previousTurn || currentBoardHash != previousBoardHash) {
          setState(() {}); // Trigger re-render on state change
        }
      }

      // Enhanced disconnection check
      if (_isInitialSyncComplete) {
        String myPlayerKey =
            widget.playerColor == 'white' ? 'player1' : 'player2';
        String opponentPlayerKey =
            widget.playerColor == 'white' ? 'player2' : 'player1';
        Timestamp? lastUpdated = data['updatedAt'] as Timestamp?;
        if (data[myPlayerKey] != null &&
            data[opponentPlayerKey] == null &&
            lastUpdated != null &&
            DateTime.now().difference(lastUpdated.toDate()).inSeconds > 30 &&
            data['status'] != 'finished') {
          _handleOpponentDisconnected();
          return;
        }
      }
    }, onError: (error) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error syncing game: $error')),
      );
      _handleOpponentDisconnected();
    });
  }

// Helper method to generate a hash of the board state
  String _getBoardHash() {
    String hash = '';
    for (int row = 0; row < boardSize; row++) {
      for (int col = 0; col < boardSize; col++) {
        final piece = board[row][col];
        hash += piece != null ? '${piece.color[0]}${piece.name}' : '-';
      }
    }
    return hash;
  }

  // Handle square tap for selecting or moving pieces
  void _onSquareTap(int row, int col) {
    if (!_isGameActive) return; // Prevent moves if game is over
    // Prevent moves if not player's turn in online mode
    if (widget.mode == 'online' && turn != widget.playerColor) return;

    final selected = board[row][col];
    if (selectedRow != null && selectedCol != null) {
      final piece = board[selectedRow!][selectedCol!];
      final captured = board[row][col];
      bool isEnPassant = false;

      // Get valid moves for the current turn
      final moves = _generateAllMoves(turn, checkKingSafety: true);
      final move = moves.firstWhere(
        (m) =>
            m['from']![0] == selectedRow &&
            m['from']![1] == selectedCol &&
            m['to']![0] == row &&
            m['to']![1] == col,
        orElse: () => <String, List<int>>{},
      );
      if (move.isEmpty) {
        // Invalid move, clear selection
        selectedRow = selectedCol = null;
        possibleMoves = [];
        setState(() {});
        return;
      }

      // Check for castling
      bool isCastling = piece!.name == 'k' && (col - selectedCol!).abs() == 2;
      if (isCastling) {
        _attemptCastling(selectedRow!, selectedCol!, row, col);
      }

      // Update halfmove clock for draw conditions
      if (piece.name == 'p' || captured != null) {
        halfmoveClock = 0;
      } else {
        halfmoveClock++;
      }

      // Increment fullmove number after black's move
      if (turn == 'black') {
        fullmoveNumber++;
      }

      // Set en passant target for double pawn moves
      List<int> newEnPassantTarget = [];
      if (piece.name == 'p' && (row - selectedRow!).abs() == 2) {
        newEnPassantTarget = [selectedRow! + (row - selectedRow!) ~/ 2, col];
      }
      enPassantTarget = newEnPassantTarget;

      // Update castling flags
      if (piece.name == 'k') {
        if (piece.color == 'white') {
          whiteKingMoved = true;
        } else {
          blackKingMoved = true;
        }
      }
      if (piece.name == 'r') {
        if (piece.color == 'white') {
          if (selectedCol == 0) whiteRookA1Moved = true;
          if (selectedCol == 7) whiteRookH1Moved = true;
        } else {
          if (selectedCol == 0) blackRookA8Moved = true;
          if (selectedCol == 7) blackRookH8Moved = true;
        }
      }

      // Handle en passant capture
      if (piece.name == 'p' &&
          enPassantTarget.isNotEmpty &&
          row == enPassantTarget[0] &&
          col == enPassantTarget[1]) {
        isEnPassant = true;
      }

      if (isEnPassant) {
        final capturedRow = turn == 'white' ? row + 1 : row - 1;
        final capturedPiece = board[capturedRow][col];
        if (capturedPiece != null) {
          if (capturedPiece.color == 'white') {
            whiteCaptured.add(capturedPiece);
          } else {
            blackCaptured.add(capturedPiece);
          }
          SoundManager().playCapture();
        }
        board[capturedRow][col] = null;
      } else if (captured != null) {
        // Handle regular capture
        if (captured.color == 'white') {
          whiteCaptured.add(captured);
        } else {
          blackCaptured.add(captured);
        }
        SoundManager().playCapture();
      } else {
        // Non-capture move
        SoundManager().playMove();
      }

      // Execute move (except for castling, handled in _attemptCastling)
      if (!isCastling) {
        board[row][col] = piece;
        board[selectedRow!][selectedCol!] = null;
      }

      // Record move for undo
      moveStack.add({
        'from': [selectedRow!, selectedCol!],
        'to': [row, col],
        'piece': piece,
        'captured': captured,
      });

      // Handle pawn promotion
      if (piece.name == 'p' && (row == 0 || row == 7)) {
        _showPromotionDialog(row, col, piece.color, () {
          _completeMove(row, col, isCastling);
        });
        return;
      }

      // Complete the move
      _completeMove(row, col, isCastling);
    } else if (selected != null && selected.color == turn) {
      // Select a piece
      selectedRow = row;
      selectedCol = col;
      possibleMoves = _generateAllMoves(turn, checkKingSafety: true)
          .where((m) => m['from']![0] == row && m['from']![1] == col)
          .map((m) => m['to']!)
          .toList();
      setState(() {});
    } else {
      // Clear selection
      selectedRow = selectedCol = null;
      possibleMoves = [];
      setState(() {});
    }
  }

  // Show dialog for pawn promotion
  void _showPromotionDialog(
      int row, int col, String color, VoidCallback onPromotionComplete) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: Colors.white.withOpacity(0.85),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          "Pawn Promotion",
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black87),
        ),
        content: Text(
          "Choose a piece to promote your pawn to:",
          style: TextStyle(color: Colors.black87),
        ),
        actions: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildPromotionOption('q', color, row, col, onPromotionComplete),
              _buildPromotionOption('r', color, row, col, onPromotionComplete),
              _buildPromotionOption('b', color, row, col, onPromotionComplete),
              _buildPromotionOption('n', color, row, col, onPromotionComplete),
            ],
          ),
        ],
      ),
    );
  }

  // Build promotion option widget
  Widget _buildPromotionOption(String pieceName, String color, int row, int col,
      VoidCallback onPromotionComplete) {
    return GestureDetector(
      onTap: () {
        Navigator.pop(context);
        setState(() {
          board[row][col] = Piece(pieceName, color);
        });
        onPromotionComplete();
      },
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 8.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/${color[0]}$pieceName.png',
              height: 40,
              fit: BoxFit.contain,
            ),
            SizedBox(height: 4),
            Text(
              pieceName == 'q'
                  ? 'Queen'
                  : pieceName == 'r'
                      ? 'Rook'
                      : pieceName == 'b'
                          ? 'Bishop'
                          : 'Knight',
              style: TextStyle(color: Colors.black87, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  // Finalize move and update game state
  void _completeMove(int row, int col, bool isCastling) {
    if (!isCastling) {
      lastMove = [
        [selectedRow!, selectedCol!],
        [row, col]
      ];
    }

    // Clear selection
    selectedRow = selectedCol = null;
    possibleMoves = [];

    // Switch turn
    turn = turn == 'white' ? 'black' : 'white';

    // Update position history and check draw conditions
    _updatePositionHistory();
    _checkDrawConditions();

    if (widget.mode == 'online') {
      // Sync game state immediately
      _syncGameState();
      _stopTimer(); // Stop current player's timer
    } else {
      if (turn == 'white') {
        blackTimeLeft = widget.timePerMove;
      } else {
        whiteTimeLeft = widget.timePerMove;
      }
      _resetTimer();
      if (widget.mode == 'ai' && turn == 'black') {
        _makeAIMove();
      }
    }

    // Check for game end
    _checkGameEnd();
    setState(() {});
  }

  // Attempt castling move
  bool _attemptCastling(int fromRow, int fromCol, int toRow, int toCol) {
    if (fromRow != toRow) return false;

    bool isWhite = turn == 'white';
    int kingRow = isWhite ? 7 : 0;
    if (fromRow != kingRow || fromCol != 4) return false;

    bool isKingSide = toCol == 6;
    bool isQueenSide = toCol == 2;

    if (!isKingSide && !isQueenSide) return false;

    // Check castling availability
    if (isWhite) {
      if (whiteKingMoved) return false;
      if (isKingSide && whiteRookH1Moved) return false;
      if (isQueenSide && whiteRookA1Moved) return false;
    } else {
      if (blackKingMoved) return false;
      if (isKingSide && blackRookH8Moved) return false;
      if (isQueenSide && blackRookA8Moved) return false;
    }

    // Check for pieces between king and rook
    int rookCol = isKingSide ? 7 : 0;
    int startCol = min(fromCol, rookCol) + 1;
    int endCol = max(fromCol, rookCol) - (isKingSide ? 1 : 0);
    for (int col = startCol; col < endCol; col++) {
      if (board[fromRow][col] != null) return false;
    }

    // Ensure king is not in check
    if (_isKingInCheck(turn)) return false;
    // Check if king passes through check
    int middleCol = isKingSide ? 5 : 3;
    board[fromRow][middleCol] = board[fromRow][4];
    board[fromRow][4] = null;
    bool throughCheck = _isKingInCheck(turn);
    board[fromRow][4] = board[fromRow][middleCol];
    board[fromRow][middleCol] = null;
    if (throughCheck) return false;

    // Execute castling
    board[fromRow][toCol] = board[fromRow][4];
    board[fromRow][4] = null;
    board[fromRow][isKingSide ? 5 : 3] = board[fromRow][rookCol];
    board[fromRow][rookCol] = null;

    lastMove = [
      [fromRow, 4],
      [toRow, toCol]
    ];

    // Update castling flags
    if (isWhite) {
      whiteKingMoved = true;
      if (isKingSide)
        whiteRookH1Moved = true;
      else
        whiteRookA1Moved = true;
    } else {
      blackKingMoved = true;
      if (isKingSide)
        blackRookH8Moved = true;
      else
        blackRookA8Moved = true;
    }

    SoundManager().playMove();
    return true;
  }

  // Sync game state to Firestore for online mode
  void _syncGameState() async {
    if (widget.gameId == null) return;

    List<Map<String, dynamic>> flatBoard = [];
    for (int row = 0; row < boardSize; row++) {
      for (int col = 0; col < boardSize; col++) {
        final piece = board[row][col];
        if (piece != null) {
          flatBoard.add({
            'row': row,
            'col': col,
            'name': piece.name,
            'color': piece.color,
          });
        }
      }
    }

    List<int> flatLastMove = lastMove.isNotEmpty
        ? [
            lastMove[0][0],
            lastMove[0][1],
            lastMove[1][0],
            lastMove[1][1],
          ]
        : [];

    final gameRef = _firestore.collection('games').doc(widget.gameId);
    await gameRef.update({
      'board': flatBoard,
      'turn': turn, // Critical: Ensure turn is updated
      'whiteTimeLeft': whiteTimeLeft,
      'blackTimeLeft': blackTimeLeft,
      'whiteCaptured': whiteCaptured.map((piece) => piece.toMap()).toList(),
      'blackCaptured': blackCaptured.map((piece) => piece.toMap()).toList(),
      'lastMove': flatLastMove,
      'castling': {
        'whiteKingMoved': whiteKingMoved,
        'whiteRookA1Moved': whiteRookA1Moved,
        'whiteRookH1Moved': whiteRookH1Moved,
        'blackKingMoved': blackKingMoved,
        'blackRookA8Moved': blackRookA8Moved,
        'blackRookH8Moved': blackRookH8Moved,
      },
      'enPassantTarget': enPassantTarget,
      'halfmoveClock': halfmoveClock,
      'fullmoveNumber': fullmoveNumber,
      'positionHistory': positionHistory,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    _checkGameEnd();
  }

  // AI move logic using minimax
  void _makeAIMove() {
    final bestMove = _findBestMove(depth: 2);
    if (bestMove != null) {
      final fromRow = bestMove['from']![0];
      final fromCol = bestMove['from']![1];
      final toRow = bestMove['to']![0];
      final toCol = bestMove['to']![1];

      final piece = board[fromRow][fromCol];
      final captured = board[toRow][toCol];

      // Record move for undo
      moveStack.add({
        'from': [fromRow, fromCol],
        'to': [toRow, toCol],
        'piece': piece,
        'captured': captured,
      });

      // Handle capture
      if (captured != null) {
        if (captured.color == 'white') {
          whiteCaptured.add(captured);
          SoundManager().playCapture();
        } else {
          blackCaptured.add(captured);
          SoundManager().playCapture();
        }
      } else {
        SoundManager().playMove();
      }

      // Execute move
      board[toRow][toCol] = piece;
      board[fromRow][fromCol] = null;

      // Auto-promote pawn to queen
      if (piece!.name == 'p' && (toRow == 0 || toRow == 7)) {
        board[toRow][toCol] = Piece('q', piece.color);
      }

      // Update last move
      lastMove = [
        [fromRow, fromCol],
        [toRow, toCol]
      ];

      // Switch turn
      turn = turn == 'white' ? 'black' : 'white';
      whiteTimeLeft = widget.timePerMove;
      _resetTimer();
      _checkGameEnd();
      setState(() {});
    }
  }

  // Find best move for AI using minimax
  Map<String, List<int>>? _findBestMove({required int depth}) {
    int bestValue = -9999;
    Map<String, List<int>>? bestMove;

    final moves = _generateAllMoves(turn, checkKingSafety: true);
    if (moves.isEmpty) return null;

    for (var move in moves) {
      final fromRow = move['from']![0];
      final fromCol = move['from']![1];
      final toRow = move['to']![0];
      final toCol = move['to']![1];

      final piece = board[fromRow][fromCol];
      final captured = board[toRow][toCol];

      // Simulate move
      board[toRow][toCol] = piece;
      board[fromRow][fromCol] = null;

      String? originalName;
      if (piece!.name == 'p' && (toRow == 0 || toRow == 7)) {
        originalName = piece.name;
        board[toRow][toCol] = Piece('q', piece.color);
      }

      // Evaluate board
      int boardValue = _minimax(
        depth - 1,
        -10000,
        10000,
        turn == 'white' ? 'black' : 'white',
      );

      // Undo move
      board[fromRow][fromCol] = piece;
      board[toRow][toCol] = captured;
      if (originalName != null) {
        board[fromRow][fromCol] = Piece(originalName, piece.color);
      }

      // Update best move
      if (boardValue > bestValue) {
        bestValue = boardValue;
        bestMove = move;
      }
    }

    return bestMove;
  }

  // Minimax algorithm for AI
  int _minimax(int depth, int alpha, int beta, String player) {
    if (depth == 0) {
      return _evaluateBoard();
    }

    final moves = _generateAllMoves(player, checkKingSafety: true);
    if (moves.isEmpty) {
      if (_isKingInCheck(player)) {
        return player == turn ? -9999 : 9999;
      }
      return 0; // Stalemate
    }

    if (player == turn) {
      // Maximizing player
      int bestValue = -9999;
      for (var move in moves) {
        final fromRow = move['from']![0];
        final fromCol = move['from']![1];
        final toRow = move['to']![0];
        final toCol = move['to']![1];

        final piece = board[fromRow][fromCol];
        final captured = board[toRow][toCol];

        board[toRow][toCol] = piece;
        board[fromRow][fromCol] = null;

        String? originalName;
        if (piece!.name == 'p' && (toRow == 0 || toRow == 7)) {
          originalName = piece.name;
          board[toRow][toCol] = Piece('q', piece.color);
        }

        bestValue = max(
          bestValue,
          _minimax(
              depth - 1, alpha, beta, player == 'white' ? 'black' : 'white'),
        );

        board[fromRow][fromCol] = piece;
        board[toRow][toCol] = captured;
        if (originalName != null) {
          board[fromRow][fromCol] = Piece(originalName, piece.color);
        }

        alpha = max(alpha, bestValue);
        if (beta <= alpha) break;
      }
      return bestValue;
    } else {
      // Minimizing player
      int bestValue = 9999;
      for (var move in moves) {
        final fromRow = move['from']![0];
        final fromCol = move['from']![1];
        final toRow = move['to']![0];
        final toCol = move['to']![1];

        final piece = board[fromRow][fromCol];
        final captured = board[toRow][toCol];

        board[toRow][toCol] = piece;
        board[fromRow][fromCol] = null;

        String? originalName;
        if (piece!.name == 'p' && (toRow == 0 || toRow == 7)) {
          originalName = piece.name;
          board[toRow][toCol] = Piece('q', piece.color);
        }

        bestValue = min(
          bestValue,
          _minimax(
              depth - 1, alpha, beta, player == 'white' ? 'black' : 'white'),
        );

        board[fromRow][fromCol] = piece;
        board[toRow][toCol] = captured;
        if (originalName != null) {
          board[fromRow][fromCol] = Piece(originalName, piece.color);
        }

        beta = min(beta, bestValue);
        if (beta <= alpha) break;
      }
      return bestValue;
    }
  }

  // Evaluate board state for AI
  int _evaluateBoard() {
    const pieceValues = {
      'p': 1,
      'n': 3,
      'b': 3,
      'r': 5,
      'q': 9,
      'k': 100,
    };
    int score = 0;
    for (var row in board) {
      for (var piece in row) {
        if (piece != null) {
          int value = pieceValues[piece.name] ?? 0;
          score += piece.color == 'white' ? value : -value;
        }
      }
    }
    return score;
  }

  // Generate all valid moves for a player
  List<Map<String, List<int>>> _generateAllMoves(String player,
      {bool checkKingSafety = false}) {
    List<Map<String, List<int>>> moves = [];
    for (int fromRow = 0; fromRow < boardSize; fromRow++) {
      for (int fromCol = 0; fromCol < boardSize; fromCol++) {
        final piece = board[fromRow][fromCol];
        if (piece != null && piece.color == player) {
          switch (piece.name) {
            case 'p':
              _generatePawnMoves(fromRow, fromCol, player, moves);
              break;
            case 'n':
              _generateKnightMoves(fromRow, fromCol, player, moves);
              break;
            case 'b':
              _generateBishopMoves(fromRow, fromCol, player, moves);
              break;
            case 'r':
              _generateRookMoves(fromRow, fromCol, player, moves);
              break;
            case 'q':
              _generateQueenMoves(fromRow, fromCol, player, moves);
              break;
            case 'k':
              _generateKingMoves(fromRow, fromCol, player, moves);
              break;
          }
        }
      }
    }

    // Filter moves to ensure king safety
    if (checkKingSafety) {
      moves = moves.where((move) {
        final fromRow = move['from']![0];
        final fromCol = move['from']![1];
        final toRow = move['to']![0];
        final toCol = move['to']![1];
        final piece = board[fromRow][fromCol];
        final captured = board[toRow][toCol];

        board[toRow][toCol] = piece;
        board[fromRow][fromCol] = null;

        bool isSafe = !_isKingInCheck(player);

        board[fromRow][fromCol] = piece;
        board[toRow][toCol] = captured;

        return isSafe;
      }).toList();
    }

    return moves;
  }

  // Generate pawn moves
  void _generatePawnMoves(int fromRow, int fromCol, String player,
      List<Map<String, List<int>>> moves) {
    int direction = player == 'white' ? -1 : 1;
    int startRow = player == 'white' ? 6 : 1;

    // Single move forward
    int toRow = fromRow + direction;
    if (_isInBounds(toRow, fromCol) && board[toRow][fromCol] == null) {
      moves.add({
        'from': [fromRow, fromCol],
        'to': [toRow, fromCol]
      });
      // Double move from starting position
      if (fromRow == startRow) {
        toRow = fromRow + 2 * direction;
        if (_isInBounds(toRow, fromCol) &&
            board[toRow][fromCol] == null &&
            board[fromRow + direction][fromCol] == null) {
          moves.add({
            'from': [fromRow, fromCol],
            'to': [toRow, fromCol]
          });
        }
      }
    }

    // Captures
    for (int dc = -1; dc <= 1; dc += 2) {
      toRow = fromRow + direction;
      int toCol = fromCol + dc;
      if (_isInBounds(toRow, toCol) &&
          board[toRow][toCol] != null &&
          board[toRow][toCol]!.color != player) {
        moves.add({
          'from': [fromRow, fromCol],
          'to': [toRow, toCol]
        });
      }
    }

    // En passant
    if (enPassantTarget.isNotEmpty) {
      toRow = fromRow + direction;
      int toCol = enPassantTarget[1];
      if (toRow == enPassantTarget[0] &&
          (fromCol - toCol).abs() == 1 &&
          _isInBounds(toRow, toCol)) {
        moves.add({
          'from': [fromRow, fromCol],
          'to': [toRow, toCol]
        });
      }
    }
  }

  // Generate knight moves
  void _generateKnightMoves(int fromRow, int fromCol, String player,
      List<Map<String, List<int>>> moves) {
    final knightMoves = [
      [-2, -1],
      [-2, 1],
      [-1, -2],
      [-1, 2],
      [1, -2],
      [1, 2],
      [2, -1],
      [2, 1],
    ];
    for (var move in knightMoves) {
      int toRow = fromRow + move[0];
      int toCol = fromCol + move[1];
      if (_isInBounds(toRow, toCol) &&
          (board[toRow][toCol] == null ||
              board[toRow][toCol]!.color != player)) {
        moves.add({
          'from': [fromRow, fromCol],
          'to': [toRow, toCol]
        });
      }
    }
  }

  // Generate bishop moves
  void _generateBishopMoves(int fromRow, int fromCol, String player,
      List<Map<String, List<int>>> moves) {
    final directions = [
      [-1, -1],
      [-1, 1],
      [1, -1],
      [1, 1],
    ];
    for (var dir in directions) {
      int dr = dir[0], dc = dir[1];
      int toRow = fromRow, toCol = fromCol;
      while (true) {
        toRow += dr;
        toCol += dc;
        if (!_isInBounds(toRow, toCol)) break;
        if (board[toRow][toCol] == null) {
          moves.add({
            'from': [fromRow, fromCol],
            'to': [toRow, toCol]
          });
        } else if (board[toRow][toCol]!.color != player) {
          moves.add({
            'from': [fromRow, fromCol],
            'to': [toRow, toCol]
          });
          break;
        } else {
          break;
        }
      }
    }
  }

  // Generate rook moves
  void _generateRookMoves(int fromRow, int fromCol, String player,
      List<Map<String, List<int>>> moves) {
    final directions = [
      [-1, 0],
      [1, 0],
      [0, -1],
      [0, 1],
    ];
    for (var dir in directions) {
      int dr = dir[0], dc = dir[1];
      int toRow = fromRow, toCol = fromCol;
      while (true) {
        toRow += dr;
        toCol += dc;
        if (!_isInBounds(toRow, toCol)) break;
        if (board[toRow][toCol] == null) {
          moves.add({
            'from': [fromRow, fromCol],
            'to': [toRow, toCol]
          });
        } else if (board[toRow][toCol]!.color != player) {
          moves.add({
            'from': [fromRow, fromCol],
            'to': [toRow, toCol]
          });
          break;
        } else {
          break;
        }
      }
    }
  }

  // Generate queen moves
  void _generateQueenMoves(int fromRow, int fromCol, String player,
      List<Map<String, List<int>>> moves) {
    _generateBishopMoves(fromRow, fromCol, player, moves);
    _generateRookMoves(fromRow, fromCol, player, moves);
  }

  // Generate king moves
  void _generateKingMoves(int fromRow, int fromCol, String player,
      List<Map<String, List<int>>> moves) {
    for (int dr = -1; dr <= 1; dr++) {
      for (int dc = -1; dc <= 1; dc++) {
        if (dr == 0 && dc == 0) continue;
        int toRow = fromRow + dr;
        int toCol = fromCol + dc;
        if (_isInBounds(toRow, toCol) &&
            (board[toRow][toCol] == null ||
                board[toRow][toCol]!.color != player)) {
          moves.add({
            'from': [fromRow, fromCol],
            'to': [toRow, toCol]
          });
        }
      }
    }

    // Castling moves
    if (player == 'white' && fromRow == 7 && fromCol == 4 && !whiteKingMoved) {
      if (!whiteRookH1Moved && board[7][5] == null && board[7][6] == null) {
        moves.add({
          'from': [fromRow, fromCol],
          'to': [fromRow, 6]
        });
      }
      if (!whiteRookA1Moved &&
          board[7][1] == null &&
          board[7][2] == null &&
          board[7][3] == null) {
        moves.add({
          'from': [fromRow, fromCol],
          'to': [fromRow, 2]
        });
      }
    } else if (player == 'black' &&
        fromRow == 0 &&
        fromCol == 4 &&
        !blackKingMoved) {
      if (!blackRookH8Moved && board[0][5] == null && board[0][6] == null) {
        moves.add({
          'from': [fromRow, fromCol],
          'to': [fromRow, 6]
        });
      }
      if (!blackRookA8Moved &&
          board[0][1] == null &&
          board[0][2] == null &&
          board[0][3] == null) {
        moves.add({
          'from': [fromRow, fromCol],
          'to': [fromRow, 2]
        });
      }
    }
  }

  // Check if a position is within board bounds
  bool _isInBounds(int row, int col) {
    return row >= 0 && row < boardSize && col >= 0 && col < boardSize;
  }

  // Check if king is in check
  bool _isKingInCheck(String player) {
    int kingRow = -1, kingCol = -1;
    for (int row = 0; row < boardSize; row++) {
      for (int col = 0; col < boardSize; col++) {
        final piece = board[row][col];
        if (piece != null && piece.name == 'k' && piece.color == player) {
          kingRow = row;
          kingCol = col;
          break;
        }
      }
      if (kingRow != -1) break;
    }
    if (kingRow == -1) return false;

    String opponent = player == 'white' ? 'black' : 'white';
    final opponentMoves = _generateAllMoves(opponent, checkKingSafety: false);
    return opponentMoves
        .any((move) => move['to']![0] == kingRow && move['to']![1] == kingCol);
  }

  // Check for checkmate or stalemate
  void _checkGameEnd() {
    String opponent = turn == 'white' ? 'black' : 'white';
    bool isInCheck = _isKingInCheck(opponent);
    final moves = _generateAllMoves(opponent, checkKingSafety: true);

    if (isInCheck && moves.isEmpty) {
      // Checkmate
      _stopTimer();
      SoundManager().playGameEnd();
      if (widget.mode == 'online') {
        _firestore.collection('games').doc(widget.gameId).update({
          'status': 'finished',
          'winner': turn,
        });
        _updatePlayerStats(turn == 'white' ? 'player1' : 'player2', true);
        _updatePlayerStats(turn == 'white' ? 'player2' : 'player1', false);
      } else if (widget.mode == 'ai') {
        _updateAIStats(turn);
      }
      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          backgroundColor: Colors.white.withOpacity(0.85),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            "Checkmate!",
            style:
                TextStyle(fontWeight: FontWeight.bold, color: Colors.black87),
          ),
          content: Text(
            "${turn[0].toUpperCase()}${turn.substring(1)} wins by checkmate!",
            style: TextStyle(color: Colors.black87),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => ThemeAndTimerSelection()),
                );
              },
              child: Text(
                "OK",
                style: TextStyle(
                    color: Colors.blue[700], fontWeight: FontWeight.w600),
              ),
            )
          ],
        ),
      );
    } else if (!isInCheck && moves.isEmpty) {
      // Stalemate
      _stopTimer();
      SoundManager().playGameEnd();
      if (widget.mode == 'online') {
        _firestore.collection('games').doc(widget.gameId).update({
          'status': 'finished',
          'winner': null,
        });
      } else if (widget.mode == 'ai') {
        _updateAIStats('draw');
      }
      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          backgroundColor: Colors.white.withOpacity(0.85),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            "Stalemate!",
            style:
                TextStyle(fontWeight: FontWeight.bold, color: Colors.black87),
          ),
          content: Text(
            "The game is a draw due to stalemate.",
            style: TextStyle(color: Colors.black87),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => ThemeAndTimerSelection()),
                );
              },
              child: Text(
                "OK",
                style: TextStyle(
                    color: Colors.blue[700], fontWeight: FontWeight.w600),
              ),
            )
          ],
        ),
      );
    }
  }

  // Check for draw conditions
  void _checkDrawConditions() {
    // Check insufficient material
    int whitePieces = 0, blackPieces = 0;
    bool whiteHasMinor = false, blackHasMinor = false;
    for (var row in board) {
      for (var piece in row) {
        if (piece == null) continue;
        if (piece.color == 'white') {
          whitePieces++;
          if (piece.name == 'n' || piece.name == 'b') whiteHasMinor = true;
        } else {
          blackPieces++;
          if (piece.name == 'n' || piece.name == 'b') blackHasMinor = true;
        }
      }
    }
    bool isDrawByMaterial = (whitePieces == 1 && blackPieces == 1) ||
        (whitePieces == 1 && blackPieces == 2 && !blackHasMinor) ||
        (blackPieces == 1 && whitePieces == 2 && !whiteHasMinor);

    // Check threefold repetition
    bool isThreefoldRepetition = false;
    if (positionHistory.isNotEmpty) {
      String currentPosition = positionHistory.last;
      int count = positionHistory.where((pos) => pos == currentPosition).length;
      if (count >= 3) isThreefoldRepetition = true;
    }

    // Check 50-move rule
    bool isFiftyMoveRule = halfmoveClock >= 100;

    if (isDrawByMaterial || isThreefoldRepetition || isFiftyMoveRule) {
      _stopTimer();
      SoundManager().playGameEnd();
      if (widget.mode == 'online') {
        _firestore.collection('games').doc(widget.gameId).update({
          'status': 'finished',
          'winner': null,
        });
      } else if (widget.mode == 'ai') {
        _updateAIStats('draw');
      }
      String reason = isDrawByMaterial
          ? "insufficient material"
          : isThreefoldRepetition
              ? "threefold repetition"
              : "50-move rule";
      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          backgroundColor: Colors.white.withOpacity(0.85),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            "Draw!",
            style:
                TextStyle(fontWeight: FontWeight.bold, color: Colors.black87),
          ),
          content: Text(
            "The game is a draw due to $reason.",
            style: TextStyle(color: Colors.black87),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => ThemeAndTimerSelection()),
                );
              },
              child: Text(
                "OK",
                style: TextStyle(
                    color: Colors.blue[700], fontWeight: FontWeight.w600),
              ),
            )
          ],
        ),
      );
    }
  }

  // Update position history for draw detection
  void _updatePositionHistory() {
    String position = '';
    List<List<String?>> boardState =
        List.generate(8, (_) => List.filled(8, null));
    for (int row = 0; row < boardSize; row++) {
      for (int col = 0; col < boardSize; col++) {
        final piece = board[row][col];
        boardState[row][col] =
            piece != null ? '${piece.color[0]}${piece.name}' : '-';
      }
    }
    for (var row in boardState) {
      for (var cell in row) {
        position += cell ?? '-';
      }
    }
    position += '|$turn|';
    position += whiteKingMoved ? '0' : '1';
    position += whiteRookA1Moved ? '0' : '1';
    position += whiteRookH1Moved ? '0' : '1';
    position += blackKingMoved ? '0' : '1';
    position += blackRookA8Moved ? '0' : '1';
    position += blackRookH8Moved ? '0' : '1';
    position +=
        '|${enPassantTarget.isNotEmpty ? enPassantTarget.join(',') : '-'}';
    positionHistory.add(position);
  }

  // Handle resignation
  void _resign() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: Colors.white.withOpacity(0.85),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          "Resign Game",
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black87),
        ),
        content: Text(
          "Are you sure you want to resign? The other player will win.",
          style: TextStyle(color: Colors.black87),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              "Cancel",
              style: TextStyle(
                  color: Colors.grey[600], fontWeight: FontWeight.w600),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _stopTimer();
              SoundManager().playGameEnd();
              if (widget.mode == 'online') {
                _firestore.collection('games').doc(widget.gameId).update({
                  'status': 'finished',
                  'winner': turn == 'white' ? 'black' : 'white',
                });
                _updatePlayerStats(
                    turn == 'white' ? 'player2' : 'player1', true);
                _updatePlayerStats(
                    turn == 'white' ? 'player1' : 'player2', false);
              } else if (widget.mode == 'ai') {
                _updateAIStats(turn == 'white' ? 'black' : 'white');
              }
              String winner = turn == 'white' ? 'black' : 'white';
              showDialog(
                context: context,
                builder: (_) => AlertDialog(
                  backgroundColor: Colors.white.withOpacity(0.85),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  title: Text(
                    "Game Over",
                    style: TextStyle(
                        fontWeight: FontWeight.bold, color: Colors.black87),
                  ),
                  content: Text(
                    "${turn[0].toUpperCase()}${turn.substring(1)} resigned.\n${winner[0].toUpperCase()}${ // Continuation from the _resign method
                    winner.substring(1)} wins!",
                    style: TextStyle(color: Colors.black87),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () {
                        Navigator.pop(context);
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(
                              builder: (_) => ThemeAndTimerSelection()),
                        );
                      },
                      child: Text(
                        "OK",
                        style: TextStyle(
                            color: Colors.blue[700],
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              );
            },
            child: Text(
              "Resign",
              style: TextStyle(
                  color: Colors.red[700], fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  // Update player stats in Firestore
  void _updatePlayerStats(String playerKey, bool won) async {
    if (widget.gameId == null) return;
    final gameDoc =
        await _firestore.collection('games').doc(widget.gameId).get();
    final playerId = gameDoc.data()![playerKey] as String?;
    if (playerId == null) return;

    final userRef = _firestore.collection('users').doc(playerId);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(userRef);
      final data = snapshot.data() ?? {'wins': 0, 'losses': 0, 'draws': 0};
      if (won) {
        transaction.update(userRef, {
          'wins': (data['wins'] ?? 0) + 1,
        });
      } else {
        transaction.update(userRef, {
          'losses': (data['losses'] ?? 0) + 1,
        });
      }
    });
  }

  // Update AI game stats
  void _updateAIStats(String winner) async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return;

    final userRef = _firestore.collection('users').doc(userId);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(userRef);
      final data =
          snapshot.data() ?? {'aiWins': 0, 'aiLosses': 0, 'aiDraws': 0};
      if (winner == 'draw') {
        transaction.update(userRef, {
          'aiDraws': (data['aiDraws'] ?? 0) + 1,
        });
      } else if ((winner == 'white' && widget.playerColor == 'white') ||
          (winner == 'black' && widget.playerColor == 'black')) {
        transaction.update(userRef, {
          'aiWins': (data['aiWins'] ?? 0) + 1,
        });
      } else {
        transaction.update(userRef, {
          'aiLosses': (data['aiLosses'] ?? 0) + 1,
        });
      }
    });
  }

  // Handle opponent disconnection
  void _handleOpponentDisconnected() {
    if (!_isGameActive) return;
    _isGameActive = false;
    _stopTimer();
    SoundManager().playGameEnd();
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: Colors.white.withOpacity(0.85),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          "Opponent Disconnected",
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black87),
        ),
        content: Text(
          "Your opponent has left the game. You win!",
          style: TextStyle(color: Colors.black87),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => ThemeAndTimerSelection()),
              );
            },
            child: Text(
              "OK",
              style: TextStyle(
                  color: Colors.blue[700], fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
    if (widget.mode == 'online' && widget.gameId != null) {
      _firestore.collection('games').doc(widget.gameId).update({
        'status': 'finished',
        'winner': widget.playerColor,
      });
      _updatePlayerStats(
          widget.playerColor == 'white' ? 'player1' : 'player2', true);
      _updatePlayerStats(
          widget.playerColor == 'white' ? 'player2' : 'player1', false);
    }
  }

  // Start move timer
  void _startTimer() {
    _stopTimer();
    if (turn != widget.playerColor || !_isGameActive)
      return; // Only start if it's this player's turn
    timer = Timer.periodic(Duration(seconds: 1), (timer) {
      setState(() {
        if (turn == 'white') {
          whiteTimeLeft--;
          if (whiteTimeLeft <= 0) {
            _stopTimer();
            _endGameByTime('black');
          }
        } else {
          blackTimeLeft--;
          if (blackTimeLeft <= 0) {
            _stopTimer();
            _endGameByTime('white');
          }
        }
        if (widget.mode == 'online') {
          _firestore.collection('games').doc(widget.gameId).update({
            'whiteTimeLeft': whiteTimeLeft,
            'blackTimeLeft': blackTimeLeft,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      });
    });
  }

  // Stop move timer
  void _stopTimer() {
    timer?.cancel();
    timer = null;
  }

  // Reset move timer
  void _resetTimer() {
    _stopTimer();
    _startTimer();
  }

  // End game due to time out
  void _endGameByTime(String winner) {
    _isGameActive = false;
    SoundManager().playGameEnd();
    if (widget.mode == 'online' && widget.gameId != null) {
      _firestore.collection('games').doc(widget.gameId).update({
        'status': 'finished',
        'winner': winner,
      });
      _updatePlayerStats(winner == 'white' ? 'player1' : 'player2', true);
      _updatePlayerStats(winner == 'white' ? 'player2' : 'player1', false);
    } else if (widget.mode == 'ai') {
      _updateAIStats(winner);
    }
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: Colors.white.withOpacity(0.85),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          "Time's Up!",
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black87),
        ),
        content: Text(
          "${winner[0].toUpperCase()}${winner.substring(1)} wins by time!",
          style: TextStyle(color: Colors.black87),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => ThemeAndTimerSelection()),
              );
            },
            child: Text(
              "OK",
              style: TextStyle(
                  color: Colors.blue[700], fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _stopTimer();
    _gameStreamSubscription?.cancel();
    if (widget.mode == 'online' && widget.gameId != null && _isGameActive) {
      String playerKey = widget.playerColor == 'white' ? 'player1' : 'player2';
      _firestore.collection('games').doc(widget.gameId).update({
        playerKey: null,
        'status': 'finished',
        'winner': widget.playerColor == 'white' ? 'black' : 'white',
      });
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    bool isSmallScreen = MediaQuery.of(context).size.width < 600;
    double boardSizePx = isSmallScreen
        ? MediaQuery.of(context).size.width * 0.9
        : min(MediaQuery.of(context).size.width * 0.6, 500.0);
    double squareSize = boardSizePx / boardSize;

    return Scaffold(
      backgroundColor: Color(0xFFF5F7FA),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        title: Text(
          "${widget.mode[0].toUpperCase()}${widget.mode.substring(1)} Game",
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
            _resign();
          },
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.person, color: Colors.black87),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => ProfileScreen()),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(height: isSmallScreen ? 16 : 20),
              // Display captured pieces (black)
              _buildCapturedPieces(
                  blackCaptured, isSmallScreen, squareSize * 0.5),
              SizedBox(height: isSmallScreen ? 8 : 10),
              // Display black's timer
              _buildTimer('Black', blackTimeLeft, isSmallScreen),
              SizedBox(height: isSmallScreen ? 8 : 10),
              // Chess board
              Container(
                width: boardSizePx,
                height: boardSizePx,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.black54, width: 2),
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 10,
                      offset: Offset(0, 5),
                    ),
                  ],
                ),
                child: Stack(
                  children: [
                    GridView.builder(
                      physics: NeverScrollableScrollPhysics(),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: boardSize,
                      ),
                      itemCount: boardSize * boardSize,
                      itemBuilder: (context, index) {
                        int row = index ~/ boardSize;
                        int col = index % boardSize;
                        bool isLightSquare = (row + col) % 2 == 0;
                        bool isSelected =
                            selectedRow == row && selectedCol == col;
                        bool isLastMove = lastMove
                            .any((move) => move[0] == row && move[1] == col);
                        bool isPossibleMove = possibleMoves
                            .any((move) => move[0] == row && move[1] == col);

                        return GestureDetector(
                          onTap: () => _onSquareTap(row, col),
                          child: Container(
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? Colors.yellow[300]
                                  : isLastMove
                                      ? Colors.yellow[100]
                                      : isPossibleMove
                                          ? Colors.green[100]
                                          : isLightSquare
                                              ? lightDarkColors[0]
                                              : lightDarkColors[1],
                              border:
                                  Border.all(color: Colors.black12, width: 0.5),
                            ),
                            child: board[row][col] != null
                                ? Image.asset(
                                    board[row][col]!.asset,
                                    fit: BoxFit.contain,
                                  )
                                : null,
                          ),
                        );
                      },
                    ),
                    if (widget.mode == 'online' && turn != widget.playerColor)
                      Container(
                        color: Colors.black.withOpacity(0.3),
                        child: Center(
                          child: Text(
                            "Opponent's Turn",
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: isSmallScreen ? 20 : 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              SizedBox(height: isSmallScreen ? 8 : 10),
              // Display white's timer
              _buildTimer('White', whiteTimeLeft, isSmallScreen),
              SizedBox(height: isSmallScreen ? 8 : 10),
              // Display captured pieces (white)
              _buildCapturedPieces(
                  whiteCaptured, isSmallScreen, squareSize * 0.5),
              SizedBox(height: isSmallScreen ? 16 : 20),
              // Resign button
              if (_isGameActive)
                GestureDetector(
                  onTap: _resign,
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: isSmallScreen ? 24 : 32,
                      vertical: isSmallScreen ? 10 : 12,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red[100],
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          offset: Offset(3, 3),
                          blurRadius: 5,
                        ),
                      ],
                    ),
                    child: Text(
                      "Resign",
                      style: TextStyle(
                        fontSize: isSmallScreen ? 16 : 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.red[800],
                      ),
                    ),
                  ),
                ),
              SizedBox(height: isSmallScreen ? 16 : 20),
            ],
          ),
        ),
      ),
    );
  }

  // Build timer display
  Widget _buildTimer(String player, int timeLeft, bool isSmallScreen) {
    return Text(
      "$player Time: ${timeLeft ~/ 60}:${(timeLeft % 60).toString().padLeft(2, '0')}",
      style: TextStyle(
        fontSize: isSmallScreen ? 16 : 18,
        fontWeight: FontWeight.w600,
        color: turn == player.toLowerCase() ? Colors.red[700] : Colors.black87,
      ),
    );
  }

  // Build captured pieces display
  Widget _buildCapturedPieces(
      List<Piece> captured, bool isSmallScreen, double pieceSize) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 4,
      runSpacing: 4,
      children: captured
          .map((piece) => SizedBox(
                width: pieceSize,
                height: pieceSize,
                child: Image.asset(
                  piece.asset,
                  fit: BoxFit.contain,
                ),
              ))
          .toList(),
    );
  }
}
