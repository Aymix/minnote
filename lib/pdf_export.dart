import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'models.dart';

/// Renders a [Note] to a PDF and opens the native print / save-as-PDF dialog
/// (works on Windows and macOS). No content leaves the device.
Future<void> exportNoteToPdf(Note note) async {
  final doc = pw.Document(title: note.displayTitle);

  final widgets = <pw.Widget>[
    pw.Text(
      note.displayTitle,
      style: pw.TextStyle(fontSize: 26, fontWeight: pw.FontWeight.bold),
    ),
    pw.SizedBox(height: 16),
  ];

  var numberedCounter = 0;
  for (final block in note.blocks) {
    if (block.type != BlockType.numbered) numberedCounter = 0;
    widgets.add(_blockToPdf(block, () => ++numberedCounter));
    widgets.add(pw.SizedBox(height: 6));
  }

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4.copyWith(
        marginLeft: 56,
        marginRight: 56,
        marginTop: 56,
        marginBottom: 56,
      ),
      build: (context) => widgets,
    ),
  );

  await Printing.layoutPdf(
    onLayout: (format) => doc.save(),
    name: '${note.displayTitle}.pdf',
  );
}

pw.Widget _blockToPdf(Block block, int Function() nextNumber) {
  switch (block.type) {
    case BlockType.heading1:
      return pw.Text(block.text,
          style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold));
    case BlockType.heading2:
      return pw.Text(block.text,
          style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold));
    case BlockType.heading3:
      return pw.Text(block.text,
          style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold));
    case BlockType.bulleted:
      return _bullet('•  ', block.text);
    case BlockType.numbered:
      return _bullet('${nextNumber()}.  ', block.text);
    case BlockType.todo:
      return _bullet(block.checked ? '☑  ' : '☐  ', block.text);
    case BlockType.code:
      return pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          color: PdfColors.grey200,
          borderRadius: pw.BorderRadius.circular(4),
        ),
        child: pw.Text(block.text,
            style: pw.TextStyle(font: pw.Font.courier(), fontSize: 11)),
      );
    case BlockType.quote:
      return pw.Container(
        padding: const pw.EdgeInsets.only(left: 12),
        decoration: const pw.BoxDecoration(
          border: pw.Border(
              left: pw.BorderSide(color: PdfColors.grey500, width: 3)),
        ),
        child: pw.Text(block.text,
            style: pw.TextStyle(
                fontStyle: pw.FontStyle.italic, color: PdfColors.grey700)),
      );
    case BlockType.callout:
      return pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          color: PdfColors.amber50,
          borderRadius: pw.BorderRadius.circular(4),
        ),
        child: pw.Text(block.text),
      );
    case BlockType.table:
      return pw.TableHelper.fromTextArray(
        cellStyle: const pw.TextStyle(fontSize: 11),
        headerStyle:
            pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
        cellAlignment: pw.Alignment.centerLeft,
        border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
        data: block.rows.isEmpty ? [<String>['']] : block.rows,
      );
    case BlockType.paragraph:
      return pw.Text(block.text, style: const pw.TextStyle(fontSize: 12));
  }
}

pw.Widget _bullet(String marker, String text) {
  return pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Text(marker, style: const pw.TextStyle(fontSize: 12)),
      pw.Expanded(
          child: pw.Text(text, style: const pw.TextStyle(fontSize: 12))),
    ],
  );
}
