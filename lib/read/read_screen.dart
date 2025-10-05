import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:url_launcher/url_launcher.dart';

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

class ReadScreen extends StatefulWidget {
  const ReadScreen({super.key});

  @override
  State<ReadScreen> createState() => _ReadScreenState();
}

class _ReadScreenState extends State<ReadScreen> {
  final MobileScannerController _controller = MobileScannerController();
  final AudioPlayer _audioPlayer = AudioPlayer();
  String? _scannedData;
  List<String> _scanHistory = [];
  DateTime? _lastScanTime;
  bool _canScan = true;

  @override
  void initState() {
    super.initState();
    _configureAudio();
  }

  Future<void> _configureAudio() async {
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
    _controller.dispose();
    _audioPlayer.dispose();
    super.dispose();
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

  void _onDetect(BarcodeCapture capture) {
    final List<Barcode> barcodes = capture.barcodes;
    for (final barcode in barcodes) {
      if (barcode.rawValue != null) {
        final String code = barcode.rawValue!;
        final now = DateTime.now();

        // 5초 제한: 마지막 스캔으로부터 5초가 지나야 다시 스캔 가능
        if (_lastScanTime != null &&
            now.difference(_lastScanTime!).inMilliseconds < 5000) {
          setState(() {
            _canScan = false;
          });
          return;
        }

        _playBeep();
        setState(() {
          _scannedData = code;
          _scanHistory.insert(0, code);
          _lastScanTime = now;
          _canScan = false;
          // 히스토리 최대 10개까지만 유지
          if (_scanHistory.length > 10) {
            _scanHistory.removeLast();
          }
        });

        // 5초 후 다시 스캔 가능
        Future.delayed(const Duration(seconds: 5), () {
          if (mounted) {
            setState(() {
              _canScan = true;
            });
          }
        });

        // QR 코드인 경우만 액션 다이얼로그 표시
        if (barcode.format == BarcodeFormat.qrCode) {
          _showActionDialog(code);
        }
        break;
      }
    }
  }

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('클립보드에 복사되었습니다')),
    );
  }

  void _clearHistory() {
    setState(() {
      _scanHistory.clear();
      _scannedData = null;
    });
  }

  // QR 코드 타입 감지
  String _detectQRType(String data) {
    if (data.startsWith('http://') || data.startsWith('https://')) {
      return 'URL';
    } else if (data.startsWith('mailto:')) {
      return '이메일';
    } else if (data.startsWith('tel:')) {
      return '전화번호';
    } else if (data.startsWith('sms:')) {
      return 'SMS';
    } else if (data.startsWith('WIFI:')) {
      return 'Wi-Fi';
    } else if (data.startsWith('BEGIN:VCARD')) {
      return '연락처';
    } else if (data.contains('@') && !data.contains(' ')) {
      return '이메일 주소';
    } else if (RegExp(r'^[\d\-\+\(\) ]+$').hasMatch(data) && data.replaceAll(RegExp(r'[\-\+\(\) ]'), '').length >= 8) {
      return '전화번호';
    } else if (data.startsWith('geo:')) {
      return '위치';
    } else if (data.startsWith('BEGIN:VEVENT')) {
      return '캘린더 이벤트';
    } else if (data.contains('play.google.com') || data.contains('apps.apple.com')) {
      return '앱 다운로드';
    } else if (data.contains('instagram.com') || data.contains('facebook.com') ||
               data.contains('twitter.com') || data.contains('youtube.com')) {
      return 'SNS';
    } else if (data.startsWith('bitcoin:') || data.startsWith('ethereum:')) {
      return '암호화폐';
    } else {
      return '텍스트';
    }
  }

  // 액션 제안
  void _showActionDialog(String data) {
    final type = _detectQRType(data);
    String title = '';
    String action = '';
    IconData icon = Icons.info;
    Color iconColor = Colors.blue;
    VoidCallback? onAction;

    switch (type) {
      case 'URL':
      case 'SNS':
      case '앱 다운로드':
        title = '웹페이지로 이동';
        action = '이 페이지로 이동할까요?';
        icon = Icons.open_in_browser;
        iconColor = Colors.blue;
        onAction = () async {
          final uri = Uri.parse(data);
          if (await canLaunchUrl(uri)) {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          }
        };
        break;
      case '이메일':
        title = '이메일 보내기';
        action = '이 주소로 이메일을 보낼까요?';
        icon = Icons.email;
        iconColor = Colors.red;
        onAction = () async {
          final uri = Uri.parse(data.startsWith('mailto:') ? data : 'mailto:$data');
          if (await canLaunchUrl(uri)) {
            await launchUrl(uri);
          }
        };
        break;
      case '이메일 주소':
        title = '이메일 보내기';
        action = '$data 로 이메일을 보낼까요?';
        icon = Icons.email;
        iconColor = Colors.red;
        onAction = () async {
          final uri = Uri.parse('mailto:$data');
          if (await canLaunchUrl(uri)) {
            await launchUrl(uri);
          }
        };
        break;
      case '전화번호':
        title = '전화 걸기';
        action = '이 번호로 전화를 걸까요?';
        icon = Icons.phone;
        iconColor = Colors.green;
        onAction = () async {
          final cleanNumber = data.replaceAll(RegExp(r'[^\d\+]'), '');
          final uri = Uri.parse(data.startsWith('tel:') ? data : 'tel:$cleanNumber');
          if (await canLaunchUrl(uri)) {
            await launchUrl(uri);
          }
        };
        break;
      case 'SMS':
        title = 'SMS 보내기';
        action = '문자 메시지를 보낼까요?';
        icon = Icons.message;
        iconColor = Colors.orange;
        onAction = () async {
          final uri = Uri.parse(data);
          if (await canLaunchUrl(uri)) {
            await launchUrl(uri);
          }
        };
        break;
      case 'Wi-Fi':
        title = 'Wi-Fi 정보';
        action = 'Wi-Fi 정보가 포함되어 있습니다.';
        icon = Icons.wifi;
        iconColor = Colors.purple;
        break;
      case '위치':
        title = '위치 보기';
        action = '지도에서 위치를 볼까요?';
        icon = Icons.location_on;
        iconColor = Colors.red;
        onAction = () async {
          final uri = Uri.parse(data);
          if (await canLaunchUrl(uri)) {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          }
        };
        break;
      case '암호화폐':
        title = '암호화폐 주소';
        action = '암호화폐 지갑 주소가 감지되었습니다.';
        icon = Icons.currency_bitcoin;
        iconColor = Colors.amber;
        break;
      default:
        title = '텍스트';
        action = '텍스트 내용입니다.';
        icon = Icons.text_fields;
        iconColor = Colors.grey;
    }

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 아이콘과 타이틀
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: iconColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: iconColor, size: 32),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        action,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // 데이터 표시
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
              ),
              child: SelectableText(
                data,
                style: const TextStyle(fontSize: 14),
              ),
            ),
            const SizedBox(height: 24),

            // 버튼들
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      _copyToClipboard(data);
                    },
                    icon: const Icon(Icons.copy),
                    label: const Text('복사'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                if (onAction != null) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        onAction?.call();
                      },
                      icon: const Icon(Icons.check),
                      label: const Text('실행'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: iconColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            SizedBox(height: MediaQuery.of(context).padding.bottom),
          ],
        ),
      ),
    );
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
          '코드 읽기',
          style: TextStyle(color: Colors.black),
        ),
        elevation: 0,
        actions: [
          if (_scanHistory.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete, color: Colors.black),
              onPressed: _clearHistory,
            ),
        ],
      ),
      body: Column(
        children: [
          // 카메라 스캐너
          Expanded(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Stack(
                  children: [
                    MobileScanner(
                      controller: _controller,
                      onDetect: _onDetect,
                    ),

                    // 크로스헤어 오버레이 (스캔 가능할 때만 표시)
                    if (_canScan)
                      Positioned.fill(
                        child: Center(
                          child: AnimatedOpacity(
                            opacity: _canScan ? 1.0 : 0.0,
                            duration: const Duration(milliseconds: 300),
                            child: SizedBox(
                              width: 250,
                              height: 250,
                              child: Stack(
                                children: [
                                  // 모서리 장식 (좌상단)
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
                                  // 모서리 장식 (우상단)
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
                                  // 모서리 장식 (좌하단)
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
                                  // 모서리 장식 (우하단)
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
                                  // 중앙 십자선
                                  const Center(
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
                      ),
                  ],
                ),
              ),
            ),
          ),

          // 스캔 결과 표시
          Expanded(
            flex: 3,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        '스캔 결과',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (_scannedData != null)
                        TextButton.icon(
                          onPressed: () => _copyToClipboard(_scannedData!),
                          icon: const Icon(Icons.copy),
                          label: const Text('복사'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // 현재 스캔된 데이터
                  if (_scannedData != null)
                    Card(
                      color: Colors.blue.shade50,
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Row(
                          children: [
                            const Icon(Icons.qr_code, color: Colors.blue),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                _scannedData!,
                                style: const TextStyle(fontSize: 16),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (_scannedData == null)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16.0),
                        child: Center(
                          child: Text(
                            'QR 코드를 스캔하세요',
                            style: TextStyle(color: Colors.grey),
                          ),
                        ),
                      ),
                    ),

                  const SizedBox(height: 16),

                  // 스캔 히스토리
                  if (_scanHistory.length > 1) ...[
                    const Text(
                      '스캔 히스토리',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: ListView.builder(
                        itemCount: _scanHistory.length - 1,
                        itemBuilder: (context, index) {
                          final data = _scanHistory[index + 1];
                          return Card(
                            child: ListTile(
                              leading: const Icon(Icons.history),
                              title: Text(data),
                              trailing: IconButton(
                                icon: const Icon(Icons.copy),
                                onPressed: () => _copyToClipboard(data),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
