import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:audioplayers/audioplayers.dart';

class QRScannerScreen extends StatefulWidget {
  final bool isAttendance;
  final Function(String) onScanComplete;

  const QRScannerScreen({
    super.key,
    required this.isAttendance,
    required this.onScanComplete,
  });

  @override
  State<QRScannerScreen> createState() => _QRScannerScreenState();
}

class _QRScannerScreenState extends State<QRScannerScreen> with WidgetsBindingObserver {
  MobileScannerController? controller;
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeController();
    _configureAudio();
  }

  void _initializeController() {
    controller = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    if (controller == null) return;

    switch (state) {
      case AppLifecycleState.resumed:
        controller?.start();
        break;
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
        controller?.stop();
        break;
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        break;
    }
  }

  Future<void> _configureAudio() async {
    // iOS에서 무음 모드에서도 소리가 나도록 설정
    await _audioPlayer.setAudioContext(
      AudioContext(
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.playback,
          options: {
            AVAudioSessionOptions.mixWithOthers,
          },
        ),
        android: AudioContextAndroid(
          isSpeakerphoneOn: true,
          stayAwake: false,
          contentType: AndroidContentType.sonification,
          usageType: AndroidUsageType.notification,
          audioFocus: AndroidAudioFocus.gain,
        ),
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    controller?.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _playBeep() async {
    HapticFeedback.heavyImpact();

    // UrlSource를 사용하여 온라인 비프음 재생
    // 무음/진동 모드에서도 소리가 남
    try {
      await _audioPlayer.play(
        UrlSource('https://www.soundjay.com/buttons/sounds/beep-07a.mp3'),
        volume: 1.0,
      );
    } catch (e) {
      // 오디오 재생 실패 시 여러 번 진동으로 폴백
      HapticFeedback.heavyImpact();
      await Future.delayed(const Duration(milliseconds: 100));
      HapticFeedback.heavyImpact();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () {
            Navigator.pop(context);
          },
        ),
        title: Text(
          widget.isAttendance ? 'ID 스캔' : '이메일 스캔',
          style: const TextStyle(color: Colors.black),
        ),
        elevation: 0,
      ),
      body: controller == null
          ? const Center(child: CircularProgressIndicator())
          : MobileScanner(
        controller: controller!,
        onDetect: (capture) {
          if (_isProcessing) return;

          final List<Barcode> barcodes = capture.barcodes;
          for (final barcode in barcodes) {
            if (barcode.rawValue != null) {
              _isProcessing = true;
              final String code = barcode.rawValue!;

              // 삑 소리 재생
              _playBeep();

              widget.onScanComplete(code);
              Navigator.pop(context);
              break;
            }
          }
        },
      ),
    );
  }
}
