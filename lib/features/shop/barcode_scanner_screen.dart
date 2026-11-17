import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/i18n/strings.dart';
import '../../theme/app_theme.dart';

/// Scans one barcode with the camera and pops with its text. The field at the
/// bottom takes a typed code too, for a smudged label or a phone whose camera
/// is off.
class BarcodeScannerScreen extends StatefulWidget {
  const BarcodeScannerScreen({super.key});

  @override
  State<BarcodeScannerScreen> createState() => _BarcodeScannerScreenState();
}

class _BarcodeScannerScreenState extends State<BarcodeScannerScreen> {
  final _scanner = MobileScannerController(
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
      BarcodeFormat.code128,
      BarcodeFormat.code39,
      BarcodeFormat.qrCode,
    ],
  );
  final _typed = TextEditingController();
  bool _done = false;

  @override
  void dispose() {
    _scanner.dispose();
    _typed.dispose();
    super.dispose();
  }

  void _finish(String code) {
    final c = code.trim();
    // A scanner reports the same code many times a second: answer once.
    if (_done || c.isEmpty) return;
    _done = true;
    Navigator.of(context).pop(c);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.scanBarcode)),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                MobileScanner(
                  controller: _scanner,
                  onDetect: (capture) {
                    for (final b in capture.barcodes) {
                      if (b.rawValue case final v?) return _finish(v);
                    }
                  },
                  errorBuilder: (context, _) => Container(
                    color: context.colors.page,
                    padding: const EdgeInsets.all(AppSpace.x5l),
                    alignment: Alignment.center,
                    child: Text(
                      s.cameraUnavailable,
                      textAlign: TextAlign.center,
                      style: sans(
                        fontSize: AppFont.bodyLg,
                        color: context.colors.muted,
                      ),
                    ),
                  ),
                ),
                // A frame to aim with.
                Center(
                  child: Container(
                    width: 260,
                    height: 150,
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.white, width: 3),
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
                Positioned(
                  left: AppSpace.page,
                  right: AppSpace.page,
                  bottom: AppSpace.x3l,
                  child: Text(
                    s.scanHint,
                    textAlign: TextAlign.center,
                    style: sans(
                      fontSize: AppFont.bodyLg,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ).copyWith(shadows: const [Shadow(blurRadius: 6)]),
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.page),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _typed,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.search,
                      onSubmitted: _finish,
                      decoration: InputDecoration(
                        labelText: s.typeBarcode,
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpace.md),
                  FilledButton(
                    onPressed: () => _finish(_typed.text),
                    child: Text(s.find),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
