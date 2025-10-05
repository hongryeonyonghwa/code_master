import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';
import 'package:cupertino_native/cupertino_native.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:audioplayers/audioplayers.dart';

// ㄱ자 모서리 그리기
class CornerPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final bool isTopLeft;
  final bool isTopRight;
  final bool isBottomLeft;
  final bool isBottomRight;

  CornerPainter({
    required this.color,
    required this.strokeWidth,
    this.isTopLeft = false,
    this.isTopRight = false,
    this.isBottomLeft = false,
    this.isBottomRight = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.square
      ..style = PaintingStyle.stroke;

    final path = Path();

    if (isTopLeft) {
      // ㄱ자 (좌상단)
      path.moveTo(size.width, 0);
      path.lineTo(0, 0);
      path.lineTo(0, size.height);
    } else if (isTopRight) {
      // ㄱ자 (우상단)
      path.moveTo(0, 0);
      path.lineTo(size.width, 0);
      path.lineTo(size.width, size.height);
    } else if (isBottomLeft) {
      // ㄱ자 (좌하단)
      path.moveTo(0, 0);
      path.lineTo(0, size.height);
      path.lineTo(size.width, size.height);
    } else if (isBottomRight) {
      // ㄱ자 (우하단)
      path.moveTo(size.width, 0);
      path.lineTo(size.width, size.height);
      path.lineTo(0, size.height);
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class WorkerScreen extends StatefulWidget {
  const WorkerScreen({super.key});

  @override
  State<WorkerScreen> createState() => _WorkerScreenState();
}

class _WorkerScreenState extends State<WorkerScreen> {
  int _tabIndex = 0;
  String? workerId;
  String? workerPosition;
  String? workerDL;
  String? workerData;
  String? workerL1;
  String? workerL2;
  String? workerL3;
  String? workerMail;

  @override
  void initState() {
    super.initState();
    _loadWorkerData();
  }

  Future<void> _loadWorkerData() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      workerId = prefs.getString('worker_id');
      workerPosition = prefs.getString('worker_position');
      workerDL = prefs.getString('worker_dl');
      workerData = prefs.getString('worker_data');
      workerL1 = prefs.getString('worker_l1');
      workerL2 = prefs.getString('worker_l2');
      workerL3 = prefs.getString('worker_l3');
      workerMail = prefs.getString('worker_mail');
    });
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
        title: const Text(
          '근로자',
          style: TextStyle(color: Colors.black),
        ),
        elevation: 0,
      ),
      body: Column(
        children: [
          Expanded(
            child: IndexedStack(
              index: _tabIndex,
              children: [
                AttendanceTab(
                  id: workerId,
                  position: workerPosition,
                  dl: workerDL,
                  data: workerData,
                  onRegister: () => _showRegisterDialog(true),
                ),
                WorkTab(
                  l1: workerL1,
                  l2: workerL2,
                  l3: workerL3,
                  mail: workerMail,
                  onRegister: () => _showRegisterDialog(false),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: Platform.isIOS
          ? CNTabBar(
              items: [
                const CNTabBarItem(
                  label: '출근',
                  icon: CNSymbol('clock.fill'),
                ),
                const CNTabBarItem(
                  label: '작업',
                  icon: CNSymbol('hammer.fill'),
                ),
              ],
              currentIndex: _tabIndex,
              onTap: (i) => setState(() => _tabIndex = i),
            )
          : BottomNavigationBar(
              currentIndex: _tabIndex,
              onTap: (index) {
                setState(() {
                  _tabIndex = index;
                });
              },
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(Icons.login),
                  label: '출근',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.work),
                  label: '작업',
                ),
              ],
            ),
    );
  }

  void _showRegisterDialog(bool isAttendance) async {
    // 데이터 다시 로드하여 UI 업데이트
    await _loadWorkerData();
    setState(() {});
  }
}

class AttendanceTab extends StatefulWidget {
  final String? id;
  final String? position;
  final String? dl;
  final String? data;
  final VoidCallback onRegister;

  const AttendanceTab({
    super.key,
    this.id,
    this.position,
    this.dl,
    this.data,
    required this.onRegister,
  });

  @override
  State<AttendanceTab> createState() => _AttendanceTabState();
}

class _AttendanceTabState extends State<AttendanceTab> with WidgetsBindingObserver {
  MobileScannerController? _controller;
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isScanning = false;
  bool _canScan = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _configureAudio();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (_controller == null) return;

    switch (state) {
      case AppLifecycleState.resumed:
        _controller?.start();
        break;
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
        _controller?.stop();
        break;
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        break;
    }
  }

  Future<void> _configureAudio() async {
    await _audioPlayer.setAudioContext(
      AudioContext(
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.playback,
          options: {AVAudioSessionOptions.mixWithOthers},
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

  Future<void> _playBeep() async {
    HapticFeedback.heavyImpact();
    try {
      await _audioPlayer.play(
        UrlSource('https://www.soundjay.com/buttons/sounds/beep-07a.mp3'),
        volume: 1.0,
      );
    } catch (e) {
      HapticFeedback.heavyImpact();
      await Future.delayed(const Duration(milliseconds: 100));
      HapticFeedback.heavyImpact();
    }
  }

  void _startScanning() {
    setState(() {
      _isScanning = true;
      _canScan = true;
      _controller = MobileScannerController(
        detectionSpeed: DetectionSpeed.noDuplicates,
      );
    });
  }

  void _stopScanning() {
    setState(() {
      _controller?.dispose();
      _controller = null;
      _isScanning = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasData = widget.data != null && widget.data!.isNotEmpty;

    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // 카메라 스캐너 (애니메이션)
            AnimatedSize(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
              child: _isScanning
                  ? Container(
                      height: 300,
                      margin: const EdgeInsets.only(bottom: 16),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: _controller == null
                            ? const Center(child: CircularProgressIndicator())
                            : Stack(
                                children: [
                                  MobileScanner(
                                    controller: _controller!,
                                    onDetect: (capture) async {
                                      if (!_canScan) return;

                                      final List<Barcode> barcodes = capture.barcodes;
                                      for (final barcode in barcodes) {
                                        if (barcode.rawValue != null) {
                                          final String code = barcode.rawValue!;

                                          setState(() {
                                            _canScan = false;
                                          });

                                          _playBeep();

                                          final prefs = await SharedPreferences.getInstance();
                                          await prefs.setString('worker_id', 'KR18861');
                                          await prefs.setString('worker_position', 'worker');
                                          await prefs.setString('worker_dl', 'Negative');
                                          await prefs.setString('worker_data', code);

                                          _stopScanning();
                                          widget.onRegister();

                                          Future.delayed(const Duration(seconds: 5), () {
                                            if (mounted) {
                                              setState(() {
                                                _canScan = true;
                                              });
                                            }
                                          });

                                          break;
                                        }
                                      }
                                    },
                                  ),
                                  // 크로스헤어 오버레이
                                  if (_canScan)
                                    Center(
                                      child: AnimatedOpacity(
                                        opacity: _canScan ? 1.0 : 0.0,
                                        duration: const Duration(milliseconds: 300),
                                        child: SizedBox(
                                          width: 250,
                                          height: 250,
                                          child: Stack(
                                            children: [
                                              // 좌상단 모서리
                                              Positioned(
                                                top: 0,
                                                left: 0,
                                                child: CustomPaint(
                                                  size: const Size(30, 30),
                                                  painter: CornerPainter(
                                                    color: Colors.red,
                                                    strokeWidth: 4,
                                                    isTopLeft: true,
                                                  ),
                                                ),
                                              ),
                                              // 우상단 모서리
                                              Positioned(
                                                top: 0,
                                                right: 0,
                                                child: CustomPaint(
                                                  size: const Size(30, 30),
                                                  painter: CornerPainter(
                                                    color: Colors.red,
                                                    strokeWidth: 4,
                                                    isTopRight: true,
                                                  ),
                                                ),
                                              ),
                                              // 좌하단 모서리
                                              Positioned(
                                                bottom: 0,
                                                left: 0,
                                                child: CustomPaint(
                                                  size: const Size(30, 30),
                                                  painter: CornerPainter(
                                                    color: Colors.red,
                                                    strokeWidth: 4,
                                                    isBottomLeft: true,
                                                  ),
                                                ),
                                              ),
                                              // 우하단 모서리
                                              Positioned(
                                                bottom: 0,
                                                right: 0,
                                                child: CustomPaint(
                                                  size: const Size(30, 30),
                                                  painter: CornerPainter(
                                                    color: Colors.red,
                                                    strokeWidth: 4,
                                                    isBottomRight: true,
                                                  ),
                                                ),
                                              ),
                                              // 중앙 포커스 아이콘
                                              Center(
                                                child: Icon(
                                                  Icons.center_focus_weak,
                                                  size: 50,
                                                  color: Colors.red,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),

            // 취소 버튼
            if (_isScanning)
              Padding(
                padding: const EdgeInsets.only(bottom: 16.0),
                child: ElevatedButton(
                  onPressed: _stopScanning,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('취소'),
                ),
              ),

            // QR 코드
            if (hasData && !_isScanning)
              Padding(
                padding: const EdgeInsets.all(20.0),
                child: PrettyQrView.data(
                  data: widget.data!,
                ),
              ),
            if (hasData && !_isScanning) const SizedBox(height: 24),

            // 정보 카드
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    _buildInfoRow('ID', widget.id ?? 'KR18861'),
                    const Divider(),
                    _buildInfoRow('Position', widget.position ?? ''),
                    const Divider(),
                    _buildInfoRow('DL', widget.dl ?? ''),
                    const Divider(),
                    _buildInfoRow('data', widget.data ?? ''),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            // 등록/변경 버튼
            if (!_isScanning)
              ElevatedButton(
                onPressed: _startScanning,
                child: Text(hasData ? '변경하기' : '등록하기'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }
}

class WorkTab extends StatefulWidget {
  final String? l1;
  final String? l2;
  final String? l3;
  final String? mail;
  final VoidCallback onRegister;

  const WorkTab({
    super.key,
    this.l1,
    this.l2,
    this.l3,
    this.mail,
    required this.onRegister,
  });

  @override
  State<WorkTab> createState() => _WorkTabState();
}

class _WorkTabState extends State<WorkTab> with WidgetsBindingObserver {
  MobileScannerController? _controller;
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isScanning = false;
  bool _canScan = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _configureAudio();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (_controller == null) return;

    switch (state) {
      case AppLifecycleState.resumed:
        _controller?.start();
        break;
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
        _controller?.stop();
        break;
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        break;
    }
  }

  Future<void> _configureAudio() async {
    await _audioPlayer.setAudioContext(
      AudioContext(
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.playback,
          options: {AVAudioSessionOptions.mixWithOthers},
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

  Future<void> _playBeep() async {
    HapticFeedback.heavyImpact();
    try {
      await _audioPlayer.play(
        UrlSource('https://www.soundjay.com/buttons/sounds/beep-07a.mp3'),
        volume: 1.0,
      );
    } catch (e) {
      HapticFeedback.heavyImpact();
      await Future.delayed(const Duration(milliseconds: 100));
      HapticFeedback.heavyImpact();
    }
  }

  void _startScanning() {
    setState(() {
      _isScanning = true;
      _canScan = true;
      _controller = MobileScannerController(
        detectionSpeed: DetectionSpeed.noDuplicates,
      );
    });
  }

  void _stopScanning() {
    setState(() {
      _controller?.dispose();
      _controller = null;
      _isScanning = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasData = widget.mail != null && widget.mail!.isNotEmpty;

    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // 카메라 스캐너 (애니메이션)
            AnimatedSize(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
              child: _isScanning
                  ? Container(
                      height: 300,
                      margin: const EdgeInsets.only(bottom: 16),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: _controller == null
                            ? const Center(child: CircularProgressIndicator())
                            : Stack(
                                children: [
                                  MobileScanner(
                                    controller: _controller!,
                                    onDetect: (capture) async {
                                      if (!_canScan) return;

                                      final List<Barcode> barcodes = capture.barcodes;
                                      for (final barcode in barcodes) {
                                        if (barcode.rawValue != null) {
                                          final String code = barcode.rawValue!;

                                          setState(() {
                                            _canScan = false;
                                          });

                                          _playBeep();

                                          final prefs = await SharedPreferences.getInstance();
                                          await prefs.setString('worker_l1', '');
                                          await prefs.setString('worker_l2', '');
                                          await prefs.setString('worker_l3', '');
                                          await prefs.setString('worker_mail', code);

                                          _stopScanning();
                                          widget.onRegister();

                                          Future.delayed(const Duration(seconds: 5), () {
                                            if (mounted) {
                                              setState(() {
                                                _canScan = true;
                                              });
                                            }
                                          });

                                          break;
                                        }
                                      }
                                    },
                                  ),
                                  // 크로스헤어 오버레이
                                  if (_canScan)
                                    Center(
                                      child: AnimatedOpacity(
                                        opacity: _canScan ? 1.0 : 0.0,
                                        duration: const Duration(milliseconds: 300),
                                        child: SizedBox(
                                          width: 250,
                                          height: 250,
                                          child: Stack(
                                            children: [
                                              // 좌상단 모서리
                                              Positioned(
                                                top: 0,
                                                left: 0,
                                                child: CustomPaint(
                                                  size: const Size(30, 30),
                                                  painter: CornerPainter(
                                                    color: Colors.red,
                                                    strokeWidth: 4,
                                                    isTopLeft: true,
                                                  ),
                                                ),
                                              ),
                                              // 우상단 모서리
                                              Positioned(
                                                top: 0,
                                                right: 0,
                                                child: CustomPaint(
                                                  size: const Size(30, 30),
                                                  painter: CornerPainter(
                                                    color: Colors.red,
                                                    strokeWidth: 4,
                                                    isTopRight: true,
                                                  ),
                                                ),
                                              ),
                                              // 좌하단 모서리
                                              Positioned(
                                                bottom: 0,
                                                left: 0,
                                                child: CustomPaint(
                                                  size: const Size(30, 30),
                                                  painter: CornerPainter(
                                                    color: Colors.red,
                                                    strokeWidth: 4,
                                                    isBottomLeft: true,
                                                  ),
                                                ),
                                              ),
                                              // 우하단 모서리
                                              Positioned(
                                                bottom: 0,
                                                right: 0,
                                                child: CustomPaint(
                                                  size: const Size(30, 30),
                                                  painter: CornerPainter(
                                                    color: Colors.red,
                                                    strokeWidth: 4,
                                                    isBottomRight: true,
                                                  ),
                                                ),
                                              ),
                                              // 중앙 포커스 아이콘
                                              Center(
                                                child: Icon(
                                                  Icons.center_focus_weak,
                                                  size: 50,
                                                  color: Colors.red,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),

            // 취소 버튼
            if (_isScanning)
              Padding(
                padding: const EdgeInsets.only(bottom: 16.0),
                child: ElevatedButton(
                  onPressed: _stopScanning,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('취소'),
                ),
              ),

            // QR 코드
            if (hasData && !_isScanning)
              Padding(
                padding: const EdgeInsets.all(20.0),
                child: PrettyQrView.data(
                  data: widget.mail!,
                ),
              ),
            if (hasData && !_isScanning) const SizedBox(height: 24),

            // 정보 카드
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    _buildInfoRow('L1', widget.l1 ?? ''),
                    const Divider(),
                    _buildInfoRow('L2', widget.l2 ?? ''),
                    const Divider(),
                    _buildInfoRow('L3', widget.l3 ?? ''),
                    const Divider(),
                    _buildInfoRow('mail', widget.mail ?? ''),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            // 등록/변경 버튼
            if (!_isScanning)
              ElevatedButton(
                onPressed: _startScanning,
                child: Text(hasData ? '변경하기' : '등록하기'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }
}
