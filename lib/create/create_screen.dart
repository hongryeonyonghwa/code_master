import 'dart:io';
import 'dart:ui' as ui;
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:barcode_widget/barcode_widget.dart' as bw;
import 'package:barcode/barcode.dart' as bc;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:image/image.dart' as img;

class CreateScreen extends StatefulWidget {
  const CreateScreen({super.key});

  @override
  State<CreateScreen> createState() => _CreateScreenState();
}

enum BarcodeType {
  qrCode('QR 코드', BarcodeFormat.qrCode),
  ean13('EAN-13', BarcodeFormat.ean13),
  ean8('EAN-8', BarcodeFormat.ean8),
  upcA('UPC-A', BarcodeFormat.upcA),
  upcE('UPC-E', BarcodeFormat.upcE),
  code128('Code 128', BarcodeFormat.code128),
  code39('Code 39', BarcodeFormat.code39),
  itf('ITF', BarcodeFormat.itf),
  pdf417('PDF417', BarcodeFormat.pdf417),
  dataMatrix('Data Matrix', BarcodeFormat.dataMatrix),
  aztec('Aztec', BarcodeFormat.aztec),
  code93('Code 93', BarcodeFormat.code93),
  codabar('Codabar', BarcodeFormat.codabar);

  final String displayName;
  final BarcodeFormat format;

  const BarcodeType(this.displayName, this.format);

  bw.Barcode get barcodeType {
    switch (this) {
      case BarcodeType.qrCode:
        return bw.Barcode.qrCode();
      case BarcodeType.ean13:
        return bw.Barcode.ean13();
      case BarcodeType.ean8:
        return bw.Barcode.ean8();
      case BarcodeType.upcA:
        return bw.Barcode.upcA();
      case BarcodeType.upcE:
        return bw.Barcode.upcE();
      case BarcodeType.code128:
        return bw.Barcode.code128();
      case BarcodeType.code39:
        return bw.Barcode.code39();
      case BarcodeType.itf:
        return bw.Barcode.itf();
      case BarcodeType.pdf417:
        return bw.Barcode.pdf417();
      case BarcodeType.dataMatrix:
        return bw.Barcode.dataMatrix();
      case BarcodeType.aztec:
        return bw.Barcode.aztec();
      case BarcodeType.code93:
        return bw.Barcode.code93();
      case BarcodeType.codabar:
        return bw.Barcode.codabar();
    }
  }
}

class _CreateScreenState extends State<CreateScreen> {
  final TextEditingController _textController = TextEditingController();
  String? _savedText;
  BarcodeType _selectedType = BarcodeType.qrCode;
  final GlobalKey _barcodeKey = GlobalKey();
  Timer? _debounceTimer;

  // EAN-13 체크섬 계산 및 검증
  String _addEan13Checksum(String data) {
    if (!RegExp(r'^\d+$').hasMatch(data)) return data;

    if (data.length == 12) {
      // 12자리면 체크섬 추가
      int sum = 0;
      for (int i = 0; i < 12; i++) {
        int digit = int.parse(data[i]);
        sum += (i % 2 == 0) ? digit : digit * 3;
      }
      int checksum = (10 - (sum % 10)) % 10;
      return data + checksum.toString();
    } else if (data.length == 13) {
      // 13자리면 체크섬 검증 후 수정
      String first12 = data.substring(0, 12);
      int sum = 0;
      for (int i = 0; i < 12; i++) {
        int digit = int.parse(first12[i]);
        sum += (i % 2 == 0) ? digit : digit * 3;
      }
      int checksum = (10 - (sum % 10)) % 10;
      return first12 + checksum.toString();
    }
    return data;
  }

  // EAN-8 체크섬 계산
  String _addEan8Checksum(String data) {
    if (data.length == 7 && RegExp(r'^\d+$').hasMatch(data)) {
      int sum = 0;
      for (int i = 0; i < 7; i++) {
        int digit = int.parse(data[i]);
        sum += (i % 2 == 0) ? digit * 3 : digit;
      }
      int checksum = (10 - (sum % 10)) % 10;
      return data + checksum.toString();
    }
    return data;
  }

  // UPC-A 체크섬 계산
  String _addUpcAChecksum(String data) {
    if (data.length == 11 && RegExp(r'^\d+$').hasMatch(data)) {
      int sum = 0;
      for (int i = 0; i < 11; i++) {
        int digit = int.parse(data[i]);
        sum += (i % 2 == 0) ? digit * 3 : digit;
      }
      int checksum = (10 - (sum % 10)) % 10;
      return data + checksum.toString();
    }
    return data;
  }

  // 바코드 데이터 전처리
  String _preprocessBarcodeData(String data) {
    // 공백, 개행, 탭 제거
    data = data.trim().replaceAll(RegExp(r'\s'), '');

    switch (_selectedType) {
      case BarcodeType.ean13:
        return _addEan13Checksum(data);
      case BarcodeType.ean8:
        return _addEan8Checksum(data);
      case BarcodeType.upcA:
        return _addUpcAChecksum(data);
      default:
        return data;
    }
  }

  @override
  void initState() {
    super.initState();
    _loadSavedText();

    // 텍스트 변경 감지
    _textController.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _textController.removeListener(_onTextChanged);
    _textController.dispose();
    super.dispose();
  }

  // 텍스트 변경 시 자동 생성
  void _onTextChanged() {
    // 기존 타이머 취소
    _debounceTimer?.cancel();

    // 텍스트가 비어있으면 바코드 삭제
    if (_textController.text.trim().isEmpty) {
      setState(() {
        _savedText = null;
      });
      return;
    }

    // 1초 후에 자동 생성 (타이핑이 멈추면)
    _debounceTimer = Timer(const Duration(seconds: 1), () {
      if (_textController.text.trim().isNotEmpty) {
        _saveText(showMessage: false);
      }
    });
  }

  Future<void> _loadSavedText() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _savedText = prefs.getString('barcode_create_text');
      final savedTypeIndex = prefs.getInt('barcode_create_type') ?? 0;
      _selectedType = BarcodeType.values[savedTypeIndex];
      if (_savedText != null) {
        _textController.text = _savedText!;
      }
    });
  }

  Future<void> _saveText({bool showMessage = true}) async {
    final originalText = _textController.text.trim();
    final processedData = _preprocessBarcodeData(originalText);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('barcode_create_text', processedData);
    await prefs.setInt('barcode_create_type', _selectedType.index);
    setState(() {
      _savedText = processedData;
      if (processedData != originalText) {
        _textController.text = processedData;
      }
    });

    if (mounted && showMessage) {
      String message = '저장되었습니다';

      if (processedData != originalText) {
        if (originalText.length == 12 && processedData.length == 13) {
          message = '체크섬이 자동으로 추가되었습니다: $processedData';
        } else if (originalText.length == 13 && processedData.length == 13) {
          final originalChecksum = originalText[12];
          final correctChecksum = processedData[12];
          message = '체크섬이 수정되었습니다: $originalChecksum → $correctChecksum (올바른 값: $processedData)';
        } else {
          message = '데이터가 처리되었습니다: $processedData';
        }
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  Future<void> _clearText() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('barcode_create_text');
    await prefs.remove('barcode_create_type');
    setState(() {
      _savedText = null;
      _textController.clear();
      _selectedType = BarcodeType.qrCode;
    });
  }

  // PNG로 저장
  Future<void> _saveAsPNG() async {
    try {
      print('PNG 저장 시작...');
      final boundary = _barcodeKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        print('오류: RenderRepaintBoundary를 찾을 수 없습니다');
        return;
      }

      print('이미지 캡처 중...');
      final image = await boundary.toImage(pixelRatio: 3.0);
      print('이미지 크기: ${image.width}x${image.height}');

      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final pngBytes = byteData!.buffer.asUint8List();
      print('PNG 바이트 크기: ${pngBytes.length}');

      final directory = await getTemporaryDirectory();
      final file = File('${directory.path}/barcode_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(pngBytes);
      print('파일 저장 완료: ${file.path}');

      final box = context.findRenderObject() as RenderBox?;
      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'Barcode PNG',
        sharePositionOrigin: box != null ? box.localToGlobal(Offset.zero) & box.size : null,
      );
      print('공유 완료');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('PNG 파일이 공유되었습니다')),
        );
      }
    } catch (e, stackTrace) {
      print('PNG 저장 오류: $e');
      print('스택 트레이스: $stackTrace');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('오류: $e')),
        );
      }
    }
  }

  // SVG로 저장
  Future<void> _saveAsSVG() async {
    try {
      if (_savedText == null) return;

      final barcode = _selectedType == BarcodeType.qrCode
          ? bc.Barcode.qrCode()
          : _getBarcodeInstance();

      final svg = barcode.toSvg(_savedText!, width: 600, height: 300);

      final directory = await getTemporaryDirectory();
      final file = File('${directory.path}/barcode_${DateTime.now().millisecondsSinceEpoch}.svg');
      await file.writeAsString(svg);

      final box = context.findRenderObject() as RenderBox?;
      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'Barcode SVG',
        sharePositionOrigin: box != null ? box.localToGlobal(Offset.zero) & box.size : null,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('SVG 파일이 공유되었습니다')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('오류: $e')),
        );
      }
    }
  }

  // PDF로 저장
  Future<void> _saveAsPDF() async {
    try {
      if (_savedText == null) return;

      final pdf = pw.Document();
      final barcode = _selectedType == BarcodeType.qrCode
          ? pw.BarcodeWidget(barcode: pw.Barcode.qrCode(), data: _savedText!, width: 200, height: 200)
          : pw.BarcodeWidget(barcode: _getPdfBarcode(), data: _savedText!, width: 400, height: 200);

      pdf.addPage(
        pw.Page(
          build: (context) => pw.Center(
            child: pw.Column(
              mainAxisAlignment: pw.MainAxisAlignment.center,
              children: [
                pw.Text(_selectedType.displayName, style: const pw.TextStyle(fontSize: 24)),
                pw.SizedBox(height: 20),
                barcode,
                pw.SizedBox(height: 20),
                pw.Text(_savedText!, style: const pw.TextStyle(fontSize: 14)),
              ],
            ),
          ),
        ),
      );

      final directory = await getTemporaryDirectory();
      final file = File('${directory.path}/barcode_${DateTime.now().millisecondsSinceEpoch}.pdf');
      await file.writeAsBytes(await pdf.save());

      final box = context.findRenderObject() as RenderBox?;
      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'Barcode PDF',
        sharePositionOrigin: box != null ? box.localToGlobal(Offset.zero) & box.size : null,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('PDF 파일이 공유되었습니다')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('오류: $e')),
        );
      }
    }
  }

  bc.Barcode _getBarcodeInstance() {
    switch (_selectedType) {
      case BarcodeType.qrCode:
        return bc.Barcode.qrCode();
      case BarcodeType.ean13:
        return bc.Barcode.ean13();
      case BarcodeType.ean8:
        return bc.Barcode.ean8();
      case BarcodeType.upcA:
        return bc.Barcode.upcA();
      case BarcodeType.upcE:
        return bc.Barcode.upcE();
      case BarcodeType.code128:
        return bc.Barcode.code128();
      case BarcodeType.code39:
        return bc.Barcode.code39();
      case BarcodeType.itf:
        return bc.Barcode.itf();
      case BarcodeType.pdf417:
        return bc.Barcode.pdf417();
      case BarcodeType.dataMatrix:
        return bc.Barcode.dataMatrix();
      case BarcodeType.aztec:
        return bc.Barcode.aztec();
      case BarcodeType.code93:
        return bc.Barcode.code93();
      case BarcodeType.codabar:
        return bc.Barcode.codabar();
    }
  }

  pw.Barcode _getPdfBarcode() {
    switch (_selectedType) {
      case BarcodeType.qrCode:
        return pw.Barcode.qrCode();
      case BarcodeType.ean13:
        return pw.Barcode.ean13();
      case BarcodeType.ean8:
        return pw.Barcode.ean8();
      case BarcodeType.upcA:
        return pw.Barcode.upcA();
      case BarcodeType.upcE:
        return pw.Barcode.upcE();
      case BarcodeType.code128:
        return pw.Barcode.code128();
      case BarcodeType.code39:
        return pw.Barcode.code39();
      case BarcodeType.itf:
        return pw.Barcode.itf();
      case BarcodeType.pdf417:
        return pw.Barcode.pdf417();
      case BarcodeType.dataMatrix:
        return pw.Barcode.dataMatrix();
      case BarcodeType.aztec:
        return pw.Barcode.aztec();
      case BarcodeType.code93:
        return pw.Barcode.code93();
      case BarcodeType.codabar:
        return pw.Barcode.codabar();
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasData = _savedText != null && _savedText!.isNotEmpty;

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
          '코드 생성',
          style: TextStyle(color: Colors.black),
        ),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              // 바코드 타입 표시
              if (hasData)
                Padding(
                  padding: const EdgeInsets.only(top: 20.0, left: 20.0, right: 20.0),
                  child: Text(
                    _selectedType.displayName,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

              // 바코드/QR 코드 (저장용)
              if (hasData)
                Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: RepaintBoundary(
                    key: _barcodeKey,
                    child: Container(
                      color: Colors.white,
                      padding: const EdgeInsets.all(20),
                      child: _selectedType == BarcodeType.qrCode
                          ? SizedBox(
                              width: 300,
                              height: 300,
                              child: PrettyQrView.data(data: _savedText!),
                            )
                          : Builder(
                              builder: (context) {
                                try {
                                  return bw.BarcodeWidget(
                                    barcode: _selectedType.barcodeType,
                                    data: _savedText!,
                                    width: 300,
                                    height: 150,
                                    drawText: true,
                                  );
                                } catch (e) {
                                  return Padding(
                                    padding: const EdgeInsets.all(16.0),
                                    child: Text(
                                      '오류: $e\n\n올바른 형식의 데이터를 입력하세요\n\n예시:\n'
                                      '- EAN-13: 12자리 또는 13자리 숫자\n'
                                      '- EAN-8: 7자리 또는 8자리 숫자\n'
                                      '- Code 128: 문자+숫자 가능\n'
                                      '- UPC-A: 11자리 또는 12자리 숫자\n'
                                      '- Code 39: 영문+숫자',
                                      style: const TextStyle(color: Colors.red, fontSize: 12),
                                      textAlign: TextAlign.center,
                                    ),
                                  );
                                }
                              },
                            ),
                    ),
                  ),
                ),

              // 저장 버튼들
              if (hasData)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      ElevatedButton.icon(
                        onPressed: _saveAsPNG,
                        icon: const Icon(Icons.image, size: 18),
                        label: const Text('PNG'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue,
                          foregroundColor: Colors.white,
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: _saveAsSVG,
                        icon: const Icon(Icons.code, size: 18),
                        label: const Text('SVG'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: _saveAsPDF,
                        icon: const Icon(Icons.picture_as_pdf, size: 18),
                        label: const Text('PDF'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              if (hasData) const SizedBox(height: 24),

              // 바코드 타입 선택
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '바코드 타입',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<BarcodeType>(
                        value: _selectedType,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                        ),
                        items: BarcodeType.values.map((type) {
                          return DropdownMenuItem(
                            value: type,
                            child: Text(type.displayName),
                          );
                        }).toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setState(() {
                              _selectedType = value;
                            });
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 입력 카드
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '바코드로 생성할 텍스트',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _textController,
                        maxLines: 5,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (value) {
                          if (value.trim().isNotEmpty) {
                            _saveText(showMessage: true);
                          }
                        },
                        decoration: const InputDecoration(
                          hintText: '텍스트를 입력하세요 (1초 후 자동 생성)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 버튼들
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  ElevatedButton.icon(
                    onPressed: _saveText,
                    icon: const Icon(Icons.save),
                    label: const Text('생성'),
                  ),
                  if (hasData)
                    OutlinedButton.icon(
                      onPressed: _clearText,
                      icon: const Icon(Icons.delete),
                      label: const Text('삭제'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
