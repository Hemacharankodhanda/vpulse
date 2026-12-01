import 'dart:convert';
import 'dart:typed_data';

/// Minimal pure-Dart PDF 1.4 generator for offline outpass slips and fallback
/// documents when running in Demo mode or generating structured passes.
class PdfDocumentBuilder {
  PdfDocumentBuilder._();

  static String _escapePdfText(String input) {
    return input
        .replaceAll(r'\', r'\\')
        .replaceAll('(', r'\(')
        .replaceAll(')', r'\)')
        .replaceAll(RegExp(r'[^\x20-\x7E]'), ' ');
  }

  /// Builds a clean single-page A4 PDF containing [title] and [lines].
  static Uint8List buildDocument({
    required String title,
    required List<String> lines,
  }) {
    final buf = StringBuffer();
    buf.writeln('BT');
    buf.writeln('/F1 18 Tf');
    buf.writeln('50 780 Td');
    buf.writeln('(${_escapePdfText(title)}) Tj');
    buf.writeln('/F1 11 Tf');
    buf.writeln('0 -28 Td');

    for (final line in lines) {
      buf.writeln('(${_escapePdfText(line)}) Tj');
      buf.writeln('0 -18 Td');
    }
    buf.writeln('ET');

    final streamStr = buf.toString();
    final streamBytes = latin1.encode(streamStr);

    final objects = <String>[
      '1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n',
      '2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n',
      '3 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>\nendobj\n',
      '4 0 obj\n<< /Length ${streamBytes.length} >>\nstream\n$streamStr\nendstream\nendobj\n',
      '5 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>\nendobj\n',
    ];

    final pdf = StringBuffer('%PDF-1.4\n');
    final offsets = <int>[0];

    for (final obj in objects) {
      offsets.add(pdf.length);
      pdf.write(obj);
    }

    final xrefOffset = pdf.length;
    pdf.writeln('xref');
    pdf.writeln('0 ${objects.length + 1}');
    pdf.writeln('0000000000 65535 f ');
    for (int i = 1; i < offsets.length; i++) {
      pdf.writeln('${offsets[i].toString().padLeft(10, '0')} 00000 n ');
    }
    pdf.writeln('trailer');
    pdf.writeln('<< /Size ${objects.length + 1} /Root 1 0 R >>');
    pdf.writeln('startxref');
    pdf.writeln('$xrefOffset');
    pdf.write('%%EOF');

    return Uint8List.fromList(latin1.encode(pdf.toString()));
  }
}
