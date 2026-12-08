import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Pure-Dart minimal PDF 1.4 multi-page generator so BUILDORA 60 estimate
/// reports work completely offline without external network plugins.
class CalculatorPdfGenerator {
  CalculatorPdfGenerator._();

  static String _sanitizeAscii(String input) {
    // Normalize INR symbol and common Unicode glyphs cleanly for Type1 Helvetica.
    final normalized = input
        .replaceAll('₹', 'Rs. ')
        .replaceAll('•', '-')
        .replaceAll('·', '-')
        .replaceAll('×', 'x')
        .replaceAll('≈', '~')
        .replaceAll('—', '-')
        .replaceAll('–', '-');
    final buf = StringBuffer();
    for (final rune in normalized.runes) {
      if (rune == 0x20 || (rune >= 0x21 && rune <= 0x7E)) {
        buf.writeCharCode(rune);
      }
    }
    return buf.toString();
  }

  static String _escapePdfText(String input) {
    return _sanitizeAscii(input)
        .replaceAll(r'\', r'\\')
        .replaceAll('(', r'\(')
        .replaceAll(')', r'\)');
  }

  /// Generates valid multi-page A4 `%PDF-1.4` bytes from structured report lines.
  static Uint8List buildPdfBytes({
    required String title,
    required String subtitle,
    required List<String> summaryLines,
    required List<String> sectionTitleLines,
    required List<String> rowLines,
    required String disclaimer,
  }) {
    final allLines = <({String text, bool bold, double size, double spaceAfter})>[
      (text: 'BUILDORA 60', bold: true, size: 11, spaceAfter: 4),
      (text: title, bold: true, size: 16, spaceAfter: 4),
      (text: subtitle, bold: false, size: 10, spaceAfter: 12),
      ...summaryLines.map(
        (l) => (text: l, bold: false, size: 10.5, spaceAfter: 5.0),
      ),
      (text: '', bold: false, size: 8, spaceAfter: 6),
      ...sectionTitleLines.map(
        (l) => (text: l, bold: true, size: 12, spaceAfter: 6.0),
      ),
      ...rowLines.map(
        (l) => (text: l, bold: false, size: 9.5, spaceAfter: 4.5),
      ),
      (text: '', bold: false, size: 8, spaceAfter: 8),
      (text: disclaimer, bold: false, size: 8.5, spaceAfter: 4),
    ];

    // Paginate onto A4 (595 x 842 pt) pages with 44pt margins.
    const double startY = 795;
    const double minY = 52;
    final pages = <List<({String text, double y, bool bold, double size})>>[];
    var currentPage = <({String text, double y, bool bold, double size})>[];
    double y = startY;

    for (final line in allLines) {
      if (y < minY) {
        pages.add(currentPage);
        currentPage = [];
        y = startY;
      }
      if (line.text.isNotEmpty) {
        currentPage.add((
          text: line.text,
          y: y,
          bold: line.bold,
          size: line.size,
        ));
      }
      y -= (line.size + line.spaceAfter);
    }
    if (currentPage.isNotEmpty || pages.isEmpty) {
      pages.add(currentPage);
    }

    // Object IDs:
    // 1: Catalog
    // 2: Pages
    // 3: Font Helvetica (/F1)
    // 4: Font Helvetica-Bold (/F2)
    // Followed by pairs: contentStreamId, pageId for each page.
    final objects = <int, List<int>>{};
    objects[1] = utf8.encode('<< /Type /Catalog /Pages 2 0 R >>');
    objects[3] = utf8.encode(
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
    );
    objects[4] = utf8.encode(
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold >>',
    );

    final pageIds = <int>[];
    var nextId = 5;
    for (final pageLines in pages) {
      final streamBuf = StringBuffer()..writeln('BT');
      for (final item in pageLines) {
        final fontRef = item.bold ? '/F2' : '/F1';
        streamBuf.writeln(
          '$fontRef ${item.size.toStringAsFixed(1)} Tf 1 0 0 1 42 ${item.y.toStringAsFixed(1)} Tm (${_escapePdfText(item.text)}) Tj',
        );
      }
      streamBuf.writeln('ET');
      final streamBytes = utf8.encode(streamBuf.toString());
      final contentId = nextId++;
      final pageId = nextId++;
      pageIds.add(pageId);

      objects[contentId] = utf8.encode(
        '<< /Length ${streamBytes.length} >>\nstream\n${utf8.decode(streamBytes)}\nendstream',
      );
      objects[pageId] = utf8.encode(
        '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> /Contents $contentId 0 R >>',
      );
    }

    final kidsRef = pageIds.map((id) => '$id 0 R').join(' ');
    objects[2] = utf8.encode(
      '<< /Type /Pages /Kids [$kidsRef] /Count ${pageIds.length} >>',
    );

    final totalCount = nextId;
    final out = BytesBuilder();
    out.add(utf8.encode('%PDF-1.4\n'));
    final offsets = List<int>.filled(totalCount, 0);

    for (var id = 1; id < totalCount; id++) {
      offsets[id] = out.length;
      out.add(utf8.encode('$id 0 obj\n'));
      out.add(objects[id]!);
      out.add(utf8.encode('\nendobj\n'));
    }

    final xrefOffset = out.length;
    out.add(utf8.encode('xref\n0 $totalCount\n0000000000 65535 f \n'));
    for (var id = 1; id < totalCount; id++) {
      out.add(
        utf8.encode('${offsets[id].toString().padLeft(10, '0')} 00000 n \n'),
      );
    }
    out.add(
      utf8.encode(
        'trailer\n<< /Size $totalCount /Root 1 0 R >>\nstartxref\n$xrefOffset\n%%EOF\n',
      ),
    );
    return out.toBytes();
  }

  /// Writes PDF to temp storage and launches system share/print sheet on mobile.
  static Future<({bool shared, int byteLength, String? filePath})>
      exportAndSharePdf({
    required Uint8List bytes,
    required String filename,
    required String subject,
  }) async {
    if (kIsWeb) {
      return (shared: true, byteLength: bytes.length, filePath: null);
    }
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$filename');
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/pdf')],
        subject: subject,
      ),
    );
    return (shared: true, byteLength: bytes.length, filePath: file.path);
  }
}
