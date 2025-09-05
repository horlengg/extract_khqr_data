import 'dart:convert';
import 'dart:developer';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:khqr_sdk/khqr_sdk.dart';
import 'package:qr_code_scanner_plus/qr_code_scanner_plus.dart';

void main(){
  runApp(
    MaterialApp(
      home: const PageScanQR(),
      debugShowCheckedModeBanner: false,
    )
  );
}

class PageScanQR extends StatefulWidget {

  const PageScanQR({super.key});

  @override
  State<PageScanQR> createState() => _PageScanQRState();
}

class _PageScanQRState extends State<PageScanQR> {
  final GlobalKey qrKey = GlobalKey(debugLabel: 'QR');
  QRViewController? controller;
  Barcode? result;

  @override
  void reassemble() {
    super.reassemble();
    if (Platform.isAndroid) {
      controller!.pauseCamera();
    }
    controller!.resumeCamera();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Extract KHQR Code'),
      ),
      body: _buildQrView(context),
    );
  }

  Widget _buildQrView(BuildContext context) {
    final scanArea = (MediaQuery.of(context).size.width < 400 || MediaQuery.of(context).size.height < 400)
                    ? 150.0
                    : 300.0;
    return QRView(
      key: qrKey,
      onQRViewCreated: _onQRViewCreated,
      overlay: QrScannerOverlayShape(
          borderColor: Colors.red,
          borderRadius: 10,
          borderLength: 30,
          borderWidth: 10,
          cutOutSize: scanArea
      ),
      onPermissionSet: (ctrl, p) => _onPermissionSet(context, ctrl, p),
    );
  }

  void _onQRViewCreated(QRViewController controller) {
    setState(() {
      this.controller = controller;
    });

    controller.scannedDataStream.listen((scanData) async {
      final code = scanData.code;

      if (code == null || code.isEmpty) return;

      // Stop camera so it doesn't keep scanning
      await controller.pauseCamera();

      // Navigate once
      if (mounted) {
        Navigator.pushReplacement(
          context,
          createRoute(ResultPage(khqrCode: code)),
        );
      }
    });
  }


  void _onPermissionSet(BuildContext context, QRViewController ctrl, bool p) {
    log('${DateTime.now().toIso8601String()}_onPermissionSet $p');
    if (!p) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('no Permission')),
      );
    }
  }
}


class ResultPage extends StatefulWidget {
  final String khqrCode;

  const ResultPage({super.key, required this.khqrCode});

  @override
  State<ResultPage> createState() => _ResultPageState();
}

class _ResultPageState extends State<ResultPage> {

  final _khqrSdk = KhqrSdk();
  Map<String, dynamic>? mapData;
  String? prettyJson;

  Future<void> loadKhqr() async {
    try {
      final khqrDecodeData = await _khqrSdk.decode(widget.khqrCode);
      if (khqrDecodeData == null) {
        setState(() => prettyJson = "❌ Failed to decode KHQR");
        return;
      }

      final mapData = khqrDecodeData.toJson();

      setState(() {
        prettyJson = const JsonEncoder.withIndent('  ').convert(mapData);
      });
    } catch (e, stack) {
      debugPrint("Error decoding KHQR: $e\n$stack");
      setState(() {
        prettyJson = "❌ Error decoding KHQR:\n$e";
      });
    }
  }


  @override
  void initState() {
    super.initState();
    loadKhqr();
  }

  void backScanQR(){
    Navigator.pushReplacement(
      context,
      createRoute(PageScanQR()),
    );
  }

  @override
  Widget build(BuildContext context) {

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: backScanQR, 
          icon: Icon(Icons.arrow_back)
        ),
        title: const Text("KHQR Details")
      ),
      body: prettyJson == null ? Center(child: CircularProgressIndicator()) : Container(
        decoration: BoxDecoration(
          color: Colors.grey[700]
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: SelectableText(
            prettyJson!,
            style: const TextStyle(
              fontFamily: 'monospace', 
              fontSize: 14,
              color: Colors.white
            ),
          ),
        ),
      ),
    );
  }
}

Route createRoute(Widget page) {
  return PageRouteBuilder(
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      const begin = Offset(1.0, 0.0); // slide from right
      const end = Offset.zero;
      const curve = Curves.easeInOut;

      var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));

      return SlideTransition(
        position: animation.drive(tween),
        child: child,
      );
    },
  );
}
