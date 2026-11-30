import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

/// Builds the printable Recovery Kit (an A4 PDF) in memory.
///
/// The PDF contains the recovery key in readable form: it is only ever
/// handed to a destination the user picks (save dialog) or to the system
/// print dialog, never written anywhere by ARKEN on its own.
abstract final class RecoveryKitDocument {
  static const fileName = 'ARKEN-Recovery-Kit.pdf';

  /// [displayKey] is the dash-separated key (`7KQ4-M2XP-…`); [created] is
  /// already formatted ("1 Dec 2026").
  static Future<Uint8List> build({
    required String displayKey,
    required String created,
  }) async {
    final groups = displayKey.split('-');
    final doc = pw.Document(
      title: 'ARKEN Recovery Kit',
      author: 'ARKEN',
      creator: 'ARKEN',
    );
    const ink = PdfColor.fromInt(0xFF111827);
    const muted = PdfColor.fromInt(0xFF475569);
    const line = PdfColor.fromInt(0xFFCBD5E1);

    pw.Widget text(String s, {double size = 11, PdfColor color = muted}) =>
        pw.Text(
          s,
          style: pw.TextStyle(fontSize: size, color: color, lineSpacing: 3),
        );

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(48),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'ARKEN',
              style: pw.TextStyle(
                fontSize: 26,
                fontWeight: pw.FontWeight.bold,
                letterSpacing: 8,
                color: ink,
              ),
            ),
            pw.SizedBox(height: 4),
            text('Recovery Kit  -  created $created', size: 12),
            pw.SizedBox(height: 28),
            pw.Text(
              'RECOVERY KEY',
              style: pw.TextStyle(
                fontSize: 10,
                letterSpacing: 2,
                fontWeight: pw.FontWeight.bold,
                color: muted,
              ),
            ),
            pw.SizedBox(height: 10),
            pw.Container(
              padding: const pw.EdgeInsets.all(18),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: ink, width: 1.5),
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
              ),
              child: pw.Wrap(
                spacing: 14,
                runSpacing: 12,
                children: [
                  for (final g in groups)
                    pw.Text(
                      g,
                      style: pw.TextStyle(
                        font: pw.Font.courierBold(),
                        fontSize: 20,
                        color: ink,
                      ),
                    ),
                ],
              ),
            ),
            pw.SizedBox(height: 28),
            pw.Text(
              'If you forget your master password',
              style: pw.TextStyle(
                fontSize: 14,
                fontWeight: pw.FontWeight.bold,
                color: ink,
              ),
            ),
            pw.SizedBox(height: 6),
            text(
              'Open ARKEN, tap "Use Recovery Kit" on the unlock screen, type '
              'this key and choose a new master password. Your items stay '
              'exactly as they are.',
            ),
            pw.SizedBox(height: 18),
            pw.Text(
              'Keep it safe',
              style: pw.TextStyle(
                fontSize: 14,
                fontWeight: pw.FontWeight.bold,
                color: ink,
              ),
            ),
            pw.SizedBox(height: 6),
            text(
              'Anyone with this key and your device can open your vault. '
              'Store the printed kit somewhere private and offline (not on '
              'your phone). ARKEN has no servers and cannot recover your '
              'vault for you.',
            ),
            pw.SizedBox(height: 36),
            text('Where I keep this kit:', color: ink),
            pw.SizedBox(height: 24),
            pw.Container(height: 1, color: line),
            pw.Spacer(),
            text(
              'If you create a new Recovery Kit in Settings, this one stops '
              'working.',
              size: 9,
            ),
          ],
        ),
      ),
    );
    return doc.save();
  }
}

/// Hands the kit PDF to the platform. Overridden with a fake in tests.
abstract interface class RecoveryKitExporter {
  /// Shows a save dialog. Returns false if the user cancelled.
  Future<bool> save(Uint8List pdf);

  /// Opens the system print dialog. Returns false if it was cancelled.
  Future<bool> print(Uint8List pdf);
}

class PlatformRecoveryKitExporter implements RecoveryKitExporter {
  const PlatformRecoveryKitExporter();

  @override
  Future<bool> save(Uint8List pdf) async {
    final path = await FilePicker.saveFile(
      dialogTitle: 'Save Recovery Kit',
      fileName: RecoveryKitDocument.fileName,
      bytes: pdf,
    );
    return path != null;
  }

  @override
  Future<bool> print(Uint8List pdf) => Printing.layoutPdf(
    name: RecoveryKitDocument.fileName,
    onLayout: (_) async => pdf,
  );
}
