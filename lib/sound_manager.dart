import 'package:audioplayers/audioplayers.dart';

class SoundManager {
  final AudioPlayer _player = AudioPlayer();

  Future<void> playMove() async {
    try {
      await _player.play(AssetSource('sounds/move.mp3'));
    } catch (e) {
      print("Error playing move sound: $e");
    }
  }

  Future<void> playCapture() async {
    try {
      await _player.play(AssetSource('sounds/capture.mp3'));
    } catch (e) {
      print("Error playing capture sound: $e");
    }
  }

  Future<void> playGameStart() async {
    try {
      await _player.play(AssetSource('sounds/game_start.mp3'));
    } catch (e) {
      print("Error playing game start sound: $e");
    }
  }

  Future<void> playGameEnd() async {
    try {
      await _player.play(AssetSource('sounds/game_end.mp3'));
    } catch (e) {
      print("Error playing game end sound: $e");
    }
  }

  void dispose() {
    _player.dispose();
  }
}