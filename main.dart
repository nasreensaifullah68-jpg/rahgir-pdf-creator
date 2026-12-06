import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

// ---------------------------------------------------------------------------
//  راہگیر پی ڈی ایف کری ایٹر
//  اخبار (زندہ صفحہ، ٹیپ کر کے ایڈٹ) / کتاب / پوسٹر
// ---------------------------------------------------------------------------

void main() => runApp(const RahgirApp());

class RahgirApp extends StatelessWidget {
  const RahgirApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'راہگیر پی ڈی ایف کری ایٹر',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF1B5E20),
        useMaterial3: true,
        textTheme: GoogleFonts.notoNaskhArabicTextTheme(),
      ),
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: const HomeScreen(),
    );
  }
}

// ===========================================================================
//  عام چیزیں: سائز، فونٹ، مددگار
// ===========================================================================

const double mm = PdfPageFormat.mm;
const pw.TextDirection rtl = pw.TextDirection.rtl;
const double kPageW = 1000.0; // اخبار کے صفحے کی چوڑائی (اسکرین پر)

final Map<String, PdfPageFormat> newspaperSizes = {
  'براڈ شیٹ (380×578 ملی میٹر)': PdfPageFormat(380 * mm, 578 * mm),
  'ٹیبلائیڈ (280×430 ملی میٹر)': PdfPageFormat(280 * mm, 430 * mm),
  'A3': PdfPageFormat.a3,
  'A4': PdfPageFormat.a4,
};

final Map<String, PdfPageFormat> bookSizes = {
  'A5': PdfPageFormat.a5,
  'A4': PdfPageFormat.a4,
  'B5 (176×250 ملی میٹر)': PdfPageFormat(176 * mm, 250 * mm),
  'پاکٹ (110×178 ملی میٹر)': PdfPageFormat(110 * mm, 178 * mm),
};

final Map<String, PdfPageFormat> posterSizes = {
  'A4': PdfPageFormat.a4,
  'A3': PdfPageFormat.a3,
  'A2 (420×594 ملی میٹر)': PdfPageFormat(420 * mm, 594 * mm),
  'A1 (594×841 ملی میٹر)': PdfPageFormat(594 * mm, 841 * mm),
};

/// نستعلیق انداز (اسکرین پر اخبار کے لیے)
TextStyle nast(double size,
    {bool bold = false, Color color = Colors.black, double height = 1.9}) {
  return GoogleFonts.notoNastaliqUrdu(
    fontSize: size,
    fontWeight: bold ? FontWeight.bold : FontWeight.normal,
    color: color,
    height: height,
  );
}

List<String> splitWords(String text, int n) {
  final words =
      text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  final per = (words.length / n).ceil();
  return List.generate(n, (i) {
    final start = i * per;
    if (start >= words.length) return '';
    final end = math.min(start + per, words.length);
    return words.sublist(start, end).join(' ');
  });
}

String _today() {
  final n = DateTime.now();
  return '${n.day}-${n.month}-${n.year}';
}

Future<Uint8List?> pickImage() async {
  final f = await ImagePicker().pickImage(source: ImageSource.gallery);
  return f?.readAsBytes();
}

Widget urduField(TextEditingController c, String label, {int lines = 1}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: c,
      maxLines: lines,
      textDirection: TextDirection.rtl,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    ),
  );
}

Widget editField(
  TextEditingController c,
  String label,
  ValueChanged<String> onChanged, {
  int lines = 1,
}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextField(
      controller: c,
      maxLines: lines,
      minLines: lines == 1 ? 1 : 2,
      textDirection: TextDirection.rtl,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
    ),
  );
}

Widget sliderRow(String label, double value, double min, double max,
    ValueChanged<double> onChanged) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('$label: ${value.round()}'),
      Slider(
        value: value.clamp(min, max).toDouble(),
        min: min,
        max: max,
        divisions: (max - min).round(),
        onChanged: onChanged,
      ),
    ],
  );
}

void openPreview(
  BuildContext context,
  String fileName,
  Future<Uint8List> Function() maker,
) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => PreviewScreen(fileName: fileName, maker: maker),
    ),
  );
}

class SizeDropdown extends StatelessWidget {
  const SizeDropdown({
    super.key,
    required this.sizes,
    required this.value,
    required this.onChanged,
  });

  final Map<String, PdfPageFormat> sizes;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<String>(
        value: value,
        decoration: const InputDecoration(
          labelText: 'سائز',
          border: OutlineInputBorder(),
        ),
        items: [
          for (final k in sizes.keys)
            DropdownMenuItem(value: k, child: Text(k)),
        ],
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      ),
    );
  }
}

// ===========================================================================
//  کتاب اور پوسٹر کے PDF (pdf پیکیج سے)
// ===========================================================================

Future<pw.ThemeData> _theme() async {
  final base = await PdfGoogleFonts.notoNastaliqUrduRegular();
  final bold = await PdfGoogleFonts.notoNastaliqUrduBold();
  return pw.ThemeData.withFont(base: base, bold: bold);
}

Future<Uint8List> pngToPdf(Uint8List png, PdfPageFormat fmt) async {
  final doc = pw.Document();
  final image = pw.MemoryImage(png);
  doc.addPage(
    pw.Page(
      pageFormat: fmt,
      margin: pw.EdgeInsets.zero,
      build: (ctx) => pw.Image(
        image,
        width: fmt.width,
        height: fmt.height,
        fit: pw.BoxFit.fill,
      ),
    ),
  );
  return doc.save();
}

// ----------------------------- کتاب ---------------------------------------

class BookData {
  BookData({
    required this.title,
    required this.author,
    required this.text,
    required this.format,
    required this.fontSize,
    required this.lineSpacing,
    required this.border,
  });

  final String title, author, text;
  final PdfPageFormat format;
  final double fontSize, lineSpacing;
  final bool border;
}

Future<Uint8List> buildBook(BookData d) async {
  final doc = pw.Document(
    theme: await _theme(),
    title: d.title,
    author: d.author,
  );
  final s = d.format.width / PdfPageFormat.a4.width;

  doc.addPage(
    pw.Page(
      pageFormat: d.format,
      margin: const pw.EdgeInsets.all(15 * mm),
      build: (ctx) => pw.Container(
        decoration: d.border
            ? pw.BoxDecoration(border: pw.Border.all(width: 3))
            : null,
        child: pw.Center(
          child: pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            children: [
              pw.Text(
                d.title,
                textDirection: rtl,
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: 44 * s,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 20 * s),
              pw.Text(
                d.author,
                textDirection: rtl,
                style: pw.TextStyle(fontSize: 22 * s),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  final bodyStyle =
      pw.TextStyle(fontSize: d.fontSize, lineSpacing: d.lineSpacing);
  final widgets = <pw.Widget>[];
  for (final raw in d.text.split('\n')) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    if (line.startsWith('#')) {
      if (widgets.isNotEmpty) widgets.add(pw.NewPage());
      widgets.add(
        pw.Center(
          child: pw.Text(
            line.replaceFirst(RegExp(r'^#+\s*'), ''),
            textDirection: rtl,
            style: pw.TextStyle(
              fontSize: d.fontSize + 10,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ),
      );
      widgets.add(pw.SizedBox(height: 14));
    } else {
      widgets.add(
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 6),
          child: pw.Text(
            line,
            textDirection: rtl,
            textAlign: pw.TextAlign.justify,
            style: bodyStyle,
          ),
        ),
      );
    }
  }
  if (widgets.isEmpty) widgets.add(pw.Text(' '));

  doc.addPage(
    pw.MultiPage(
      pageTheme: pw.PageTheme(
        pageFormat: d.format,
        margin: const pw.EdgeInsets.fromLTRB(18 * mm, 18 * mm, 18 * mm, 20 * mm),
        buildBackground: d.border
            ? (ctx) => pw.FullPage(
                  ignoreMargins: true,
                  child: pw.Container(
                    margin: const pw.EdgeInsets.all(8 * mm),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(width: 1.2),
                    ),
                  ),
                )
            : null,
      ),
      footer: (ctx) => pw.Center(
        child: pw.Text('${ctx.pageNumber}',
            style: const pw.TextStyle(fontSize: 10)),
      ),
      build: (ctx) => widgets,
    ),
  );
  return doc.save();
}

// ----------------------------- پوسٹر -------------------------------------

class PosterTemplate {
  PosterTemplate(this.name, String bg, String fg, String accent)
      : bg = PdfColor.fromHex(bg),
        fg = PdfColor.fromHex(fg),
        accent = PdfColor.fromHex(accent);

  final String name;
  final PdfColor bg, fg, accent;
}

final List<PosterTemplate> posterTemplates = [
  PosterTemplate('سبز (جلسہ / دین)', '#F1F8E9', '#1B1B1B', '#1B5E20'),
  PosterTemplate('نیلا (تعلیم)', '#E3F2FD', '#102027', '#0D47A1'),
  PosterTemplate('سرخ (شادی)', '#FFF3E0', '#3E2723', '#B71C1C'),
  PosterTemplate('سیاہ و سنہری (دکان)', '#111111', '#F5F5F5', '#FFC107'),
  PosterTemplate('سادہ سفید', '#FFFFFF', '#000000', '#333333'),
];

class PosterData {
  PosterData({
    required this.title,
    required this.subtitle,
    required this.body,
    required this.contact,
    required this.format,
    required this.template,
    required this.border,
    this.image,
  });

  final String title, subtitle, body, contact;
  final PdfPageFormat format;
  final int template;
  final bool border;
  final Uint8List? image;
}

Future<Uint8List> buildPoster(PosterData d) async {
  final doc = pw.Document(theme: await _theme());
  final t = posterTemplates[d.template];
  final s = d.format.width / PdfPageFormat.a4.width;
  final img = d.image == null ? null : pw.MemoryImage(d.image!);

  pw.TextStyle st(double size, {bool bold = false, PdfColor? color}) =>
      pw.TextStyle(
        fontSize: size * s,
        color: color ?? t.fg,
        fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
      );

  doc.addPage(
    pw.Page(
      pageFormat: d.format,
      margin: pw.EdgeInsets.zero,
      build: (ctx) => pw.Container(
        width: d.format.width,
        height: d.format.height,
        color: t.bg,
        padding: const pw.EdgeInsets.all(12 * mm),
        child: pw.Container(
          padding: const pw.EdgeInsets.all(10 * mm),
          decoration: d.border
              ? pw.BoxDecoration(
                  border: pw.Border.all(color: t.accent, width: 4 * s),
                )
              : null,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Text(
                d.title,
                textDirection: rtl,
                textAlign: pw.TextAlign.center,
                style: st(48, bold: true, color: t.accent),
              ),
              if (d.subtitle.isNotEmpty) ...[
                pw.SizedBox(height: 8 * s),
                pw.Text(
                  d.subtitle,
                  textDirection: rtl,
                  textAlign: pw.TextAlign.center,
                  style: st(22),
                ),
              ],
              if (img != null) ...[
                pw.SizedBox(height: 10 * s),
                pw.SizedBox(
                  height: 120 * mm * s,
                  child: pw.ClipRect(
                    child: pw.Image(img, fit: pw.BoxFit.cover),
                  ),
                ),
              ],
              pw.Expanded(
                child: pw.Center(
                  child: pw.Text(
                    d.body,
                    textDirection: rtl,
                    textAlign: pw.TextAlign.center,
                    style: st(20),
                  ),
                ),
              ),
              if (d.contact.isNotEmpty)
                pw.Container(
                  color: t.accent,
                  padding: pw.EdgeInsets.all(8 * s),
                  child: pw.Text(
                    d.contact,
                    textDirection: rtl,
                    textAlign: pw.TextAlign.center,
                    style: st(16, bold: true, color: t.bg),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
  return doc.save();
}

// ===========================================================================
//  اخبار کا ماڈل (صفحہ = پیشانی + پٹیاں، پٹی = حصے)
// ===========================================================================

class Mast {
  Mast({
    this.name = 'روزنامہ راہگیر',
    this.tagline = 'یہاں آیت، حدیث یا نعرہ لکھیں',
    this.date = '',
    this.issue = 'جلد 1 شمارہ 1',
    this.price = 'قیمت 20 روپے',
    this.editor = 'چیف ایڈیٹر: ',
    this.city = 'لاہور',
  });

  String name, tagline, date, issue, price, editor, city;
}

class Block {
  Block({
    this.headline = '',
    this.subhead = '',
    this.body = '',
    this.caption = '',
    this.span = 2,
    this.bodyCols = 2,
    this.headSize = 28,
    this.bodySize = 13,
    this.dark = false,
    this.boxed = false,
    this.center = false,
    this.photo = false,
    this.image,
  });

  String headline, subhead, body, caption;
  int span, bodyCols;
  double headSize, bodySize;
  bool dark, boxed, center, photo;
  Uint8List? image;
}

class Band {
  Band({this.flex = 3, required this.blocks});

  int flex;
  List<Block> blocks;
}

class Paper {
  Paper({required this.m, required this.rows, this.cols = 6});

  Mast m;
  List<Band> rows;
  int cols;
}

const String kFiller =
    'یہاں خبر کا متن لکھیں۔ یہ عبارت صرف نمونے کے طور پر رکھی گئی ہے تاکہ خبر کی جگہ اور کالم نظر آئیں۔ اس پر ٹیپ کر کے اپنی خبر لکھیں، سرخی کا سائز بدلیں اور کالم کم یا زیادہ کریں۔';

String filler(int n) => List.filled(n, kFiller).join(' ');

Block newStory(
  int span, {
  String head = 'خبر کی سرخی یہاں لکھیں',
  double hs = 28,
  int cols = 2,
  bool photo = false,
  int n = 3,
}) {
  return Block(
    headline: head,
    body: filler(n),
    span: span,
    bodyCols: cols,
    headSize: hs,
    photo: photo,
    caption: photo ? 'تصویر کا عنوان' : '',
  );
}

Block newPhoto(int span) {
  return Block(span: span, photo: true, caption: 'تصویر کا عنوان', bodyCols: 1);
}

Block newAd(int span) {
  return Block(
    headline: 'یہاں اشتہار لکھیں',
    body: 'رابطہ: 0300-0000000',
    span: span,
    bodyCols: 1,
    headSize: 30,
    boxed: true,
    center: true,
  );
}

const List<String> templateNames = [
  'پہلا صفحہ (نمونہ)',
  'اندرونی صفحہ (نمونہ)',
  'خالی صفحہ',
];

Paper makeTemplate(int i) {
  final m = Mast(date: _today());
  if (i == 0) {
    return Paper(m: m, rows: [
      Band(flex: 4, blocks: [
        newStory(4,
            head: 'سب سے اہم خبر کی بڑی سرخی',
            hs: 46,
            cols: 3,
            photo: true,
            n: 4),
        newStory(2, head: 'دوسری اہم خبر', hs: 28, cols: 2, n: 4),
      ]),
      Band(flex: 3, blocks: [
        newStory(2, head: 'تیسری خبر کی سرخی', hs: 24, photo: true),
        newStory(2, head: 'چوتھی خبر کی سرخی', hs: 24),
        newStory(2, head: 'پانچویں خبر کی سرخی', hs: 24),
      ]),
      Band(flex: 3, blocks: [
        newPhoto(2),
        newStory(4, head: 'چھٹی خبر کی نمایاں سرخی', hs: 36, cols: 3),
      ]),
      Band(flex: 2, blocks: [
        newAd(2),
        newStory(2, head: 'ساتویں خبر', hs: 22, cols: 2, n: 2),
        newStory(2, head: 'آٹھویں خبر', hs: 22, cols: 2, n: 2),
      ]),
    ]);
  }
  if (i == 1) {
    return Paper(m: m, rows: [
      Band(flex: 3, blocks: [
        newStory(3, head: 'پہلی خبر کی سرخی', hs: 30, cols: 2, photo: true),
        newStory(3, head: 'دوسری خبر کی سرخی', hs: 30, cols: 2),
      ]),
      Band(flex: 3, blocks: [
        newStory(2, head: 'تیسری خبر', hs: 24),
        newStory(2, head: 'چوتھی خبر', hs: 24, photo: true),
        newStory(2, head: 'پانچویں خبر', hs: 24),
      ]),
      Band(flex: 3, blocks: [
        newStory(4, head: 'نمایاں خبر کی سرخی', hs: 34, cols: 3),
        newAd(2),
      ]),
    ]);
  }
  return Paper(m: m, rows: [
    Band(flex: 3, blocks: [newStory(6, head: 'سرخی یہاں لکھیں', hs: 40, cols: 4)]),
  ]);
}

// ===========================================================================
//  اخبار کے صفحے کی تصویر (اسکرین پر بھی، PDF میں بھی یہی)
// ===========================================================================

class PaperView extends StatelessWidget {
  const PaperView({
    super.key,
    required this.paper,
    required this.ratio,
    required this.selBand,
    required this.selBlock,
    required this.selMast,
    required this.export,
    required this.onBlock,
    required this.onMast,
    required this.onEmpty,
  });

  final Paper paper;
  final double ratio;
  final int? selBand;
  final int? selBlock;
  final bool selMast;
  final bool export;
  final void Function(int, int) onBlock;
  final VoidCallback onMast;
  final VoidCallback onEmpty;

  @override
  Widget build(BuildContext context) {
    final bands = <Widget>[];
    for (var b = 0; b < paper.rows.length; b++) {
      final band = paper.rows[b];
      final blocks = <Widget>[];
      for (var i = 0; i < band.blocks.length; i++) {
        final blk = band.blocks[i];
        final sel = !export && selBand == b && selBlock == i;
        blocks.add(
          Expanded(
            flex: blk.span < 1 ? 1 : blk.span,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onBlock(b, i),
              child: Container(
                decoration: BoxDecoration(
                  border: Border(
                    top: b > 0
                        ? const BorderSide(width: 1.2)
                        : BorderSide.none,
                    left: i < band.blocks.length - 1
                        ? const BorderSide(width: 0.8)
                        : BorderSide.none,
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(5),
                      child: _content(blk),
                    ),
                    if (sel)
                      IgnorePointer(
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: const Color(0xFF1565C0),
                              width: 4,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      }
      bands.add(
        Expanded(
          flex: band.flex < 1 ? 1 : band.flex,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: blocks,
          ),
        ),
      );
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: GestureDetector(
        onTap: onEmpty,
        child: Container(
          width: kPageW,
          height: kPageW * ratio,
          color: Colors.white,
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              _masthead(),
              const SizedBox(height: 4),
              ...bands,
            ],
          ),
        ),
      ),
    );
  }

  Widget _masthead() {
    final m = paper.m;
    final selected = !export && selMast;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onMast,
      child: Container(
        decoration: BoxDecoration(
          color: selected ? const Color(0x331565C0) : null,
          border: const Border(
            top: BorderSide(width: 3),
            bottom: BorderSide(width: 3),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (m.tagline.isNotEmpty)
              Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(width: 0.8)),
                ),
                child: Text(
                  m.tagline,
                  textAlign: TextAlign.center,
                  style: nast(14, bold: true, height: 1.8),
                ),
              ),
            SizedBox(
              height: 140,
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              m.name,
                              style: nast(72, bold: true, height: 1.5),
                            ),
                            if (m.city.isNotEmpty)
                              Text(
                                m.city,
                                style: nast(18, bold: true, height: 1.5),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const VerticalDivider(
                    width: 12,
                    thickness: 0.8,
                    color: Colors.black,
                  ),
                  Expanded(
                    flex: 2,
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(m.date, style: nast(14, bold: true, height: 1.7)),
                            Text(m.issue, style: nast(14, height: 1.7)),
                            Text(m.price, style: nast(14, height: 1.7)),
                            Text(m.editor, style: nast(14, height: 1.7)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(Block b) {
    final kids = <Widget>[];
    if (b.headline.isNotEmpty) {
      kids.add(
        Container(
          width: double.infinity,
          color: b.dark ? Colors.black : null,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            b.headline,
            textAlign: b.center ? TextAlign.center : TextAlign.start,
            style: nast(
              b.headSize,
              bold: true,
              color: b.dark ? Colors.white : Colors.black,
              height: 1.5,
            ),
          ),
        ),
      );
    }
    if (b.subhead.isNotEmpty) {
      kids.add(
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            b.subhead,
            textAlign: b.center ? TextAlign.center : TextAlign.start,
            style: nast(b.bodySize + 3, bold: true, height: 1.7),
          ),
        ),
      );
    }
    if (b.photo) kids.add(Expanded(flex: 3, child: _photo(b)));
    if (b.body.isNotEmpty) kids.add(Expanded(flex: 4, child: _bodyCols(b)));

    Widget inner = ClipRect(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: kids,
      ),
    );
    if (b.boxed) {
      inner = Container(
        decoration: BoxDecoration(border: Border.all(width: 2.5)),
        padding: const EdgeInsets.all(4),
        child: inner,
      );
    }
    return inner;
  }

  Widget _photo(Block b) {
    Widget img;
    if (b.image != null) {
      img = Image.memory(
        b.image!,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        cacheWidth: 1200,
      );
    } else if (export) {
      img = const SizedBox.shrink();
    } else {
      img = Container(
        color: const Color(0xFFE0E0E0),
        child: const Center(
          child: Icon(Icons.add_a_photo, size: 40, color: Colors.black38),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: ClipRect(child: img)),
        if (b.caption.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              b.caption,
              textAlign: TextAlign.center,
              style: nast(10.5, height: 1.8),
            ),
          ),
      ],
    );
  }

  Widget _bodyCols(Block b) {
    final n = b.bodyCols < 1 ? 1 : b.bodyCols;
    final parts = splitWords(b.body, n);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < n; i++)
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                border: Border(
                  left: i < n - 1
                      ? const BorderSide(width: 0.6)
                      : BorderSide.none,
                ),
              ),
              child: ClipRect(
                child: Text(
                  parts[i],
                  textAlign: b.center ? TextAlign.center : TextAlign.justify,
                  style: nast(b.bodySize, height: 1.9),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ===========================================================================
//  ایڈیٹر کے پینل
// ===========================================================================

class MastEditor extends StatefulWidget {
  const MastEditor({
    super.key,
    required this.mast,
    required this.onChanged,
    required this.onClose,
  });

  final Mast mast;
  final VoidCallback onChanged;
  final VoidCallback onClose;

  @override
  State<MastEditor> createState() => _MastEditorState();
}

class _MastEditorState extends State<MastEditor> {
  late final TextEditingController name =
      TextEditingController(text: widget.mast.name);
  late final TextEditingController tagline =
      TextEditingController(text: widget.mast.tagline);
  late final TextEditingController date =
      TextEditingController(text: widget.mast.date);
  late final TextEditingController issue =
      TextEditingController(text: widget.mast.issue);
  late final TextEditingController price =
      TextEditingController(text: widget.mast.price);
  late final TextEditingController editor =
      TextEditingController(text: widget.mast.editor);
  late final TextEditingController city =
      TextEditingController(text: widget.mast.city);

  @override
  Widget build(BuildContext context) {
    final m = widget.mast;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'اخبار کا نام اور پیشانی',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ),
            TextButton(onPressed: widget.onClose, child: const Text('بند کریں')),
          ],
        ),
        editField(name, 'اخبار کا نام', (v) {
          m.name = v;
          widget.onChanged();
        }),
        editField(tagline, 'اوپر کی سطر (آیت / نعرہ)', (v) {
          m.tagline = v;
          widget.onChanged();
        }),
        editField(city, 'شہر', (v) {
          m.city = v;
          widget.onChanged();
        }),
        editField(date, 'تاریخ', (v) {
          m.date = v;
          widget.onChanged();
        }),
        editField(issue, 'جلد / شمارہ', (v) {
          m.issue = v;
          widget.onChanged();
        }),
        editField(price, 'قیمت', (v) {
          m.price = v;
          widget.onChanged();
        }),
        editField(editor, 'چیف ایڈیٹر', (v) {
          m.editor = v;
          widget.onChanged();
        }),
      ],
    );
  }
}

class BlockEditor extends StatefulWidget {
  const BlockEditor({
    super.key,
    required this.block,
    required this.band,
    required this.cols,
    required this.onChanged,
    required this.onClose,
    required this.onDelete,
    required this.onMove,
    required this.onAddHere,
    required this.onBandMove,
    required this.onBandDelete,
    required this.onAddBand,
  });

  final Block block;
  final Band band;
  final int cols;
  final VoidCallback onChanged;
  final VoidCallback onClose;
  final VoidCallback onDelete;
  final void Function(int) onMove;
  final void Function(Block) onAddHere;
  final void Function(int) onBandMove;
  final VoidCallback onBandDelete;
  final void Function(Block) onAddBand;

  @override
  State<BlockEditor> createState() => _BlockEditorState();
}

class _BlockEditorState extends State<BlockEditor> {
  late final TextEditingController head =
      TextEditingController(text: widget.block.headline);
  late final TextEditingController sub =
      TextEditingController(text: widget.block.subhead);
  late final TextEditingController body =
      TextEditingController(text: widget.block.body);
  late final TextEditingController cap =
      TextEditingController(text: widget.block.caption);

  void touch() {
    widget.onChanged();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.block;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'خبر / حصے کی ترتیب',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ),
            TextButton(onPressed: widget.onClose, child: const Text('بند کریں')),
          ],
        ),
        editField(head, 'سرخی', (v) {
          b.headline = v;
          widget.onChanged();
        }),
        editField(sub, 'ذیلی سرخی', (v) {
          b.subhead = v;
          widget.onChanged();
        }),
        editField(body, 'خبر کا متن', (v) {
          b.body = v;
          widget.onChanged();
        }, lines: 6),
        sliderRow('سرخی کا سائز', b.headSize, 14, 100, (v) {
          b.headSize = v;
          touch();
        }),
        sliderRow('متن کا سائز', b.bodySize, 9, 26, (v) {
          b.bodySize = v;
          touch();
        }),
        sliderRow('متن کے کالم', b.bodyCols.toDouble(), 1, 4, (v) {
          b.bodyCols = v.round();
          touch();
        }),
        sliderRow('چوڑائی (صفحے کے کالم)', b.span.toDouble(), 1,
            widget.cols.toDouble(), (v) {
          b.span = v.round();
          touch();
        }),
        sliderRow('پٹی کی اونچائی', widget.band.flex.toDouble(), 1, 10, (v) {
          widget.band.flex = v.round();
          touch();
        }),
        SwitchListTile(
          dense: true,
          title: const Text('سرخی سیاہ پٹی میں'),
          value: b.dark,
          onChanged: (v) {
            b.dark = v;
            touch();
          },
        ),
        SwitchListTile(
          dense: true,
          title: const Text('چوکور خانہ (بارڈر)'),
          value: b.boxed,
          onChanged: (v) {
            b.boxed = v;
            touch();
          },
        ),
        SwitchListTile(
          dense: true,
          title: const Text('درمیان میں لکھیں'),
          value: b.center,
          onChanged: (v) {
            b.center = v;
            touch();
          },
        ),
        SwitchListTile(
          dense: true,
          title: const Text('تصویر کی جگہ'),
          value: b.photo,
          onChanged: (v) {
            b.photo = v;
            touch();
          },
        ),
        if (b.photo) ...[
          editField(cap, 'تصویر کا عنوان', (v) {
            b.caption = v;
            widget.onChanged();
          }),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final bytes = await pickImage();
                    if (bytes != null) {
                      b.image = bytes;
                      touch();
                    }
                  },
                  icon: const Icon(Icons.image),
                  label: Text(b.image == null ? 'تصویر چنیں' : 'تصویر بدلیں'),
                ),
              ),
              if (b.image != null)
                IconButton(
                  onPressed: () {
                    b.image = null;
                    touch();
                  },
                  icon: const Icon(Icons.delete_outline),
                ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            OutlinedButton(
              onPressed: () => widget.onMove(-1),
              child: const Text('دائیں طرف'),
            ),
            OutlinedButton(
              onPressed: () => widget.onMove(1),
              child: const Text('بائیں طرف'),
            ),
            OutlinedButton(
              onPressed: () => widget.onAddHere(newStory(2)),
              child: const Text('اسی پٹی میں نئی خبر'),
            ),
            OutlinedButton(
              onPressed: () => widget.onAddHere(newPhoto(2)),
              child: const Text('اسی پٹی میں تصویر'),
            ),
            OutlinedButton(
              onPressed: () => widget.onAddBand(newStory(6)),
              child: const Text('نیچے نئی پٹی'),
            ),
            OutlinedButton(
              onPressed: () => widget.onBandMove(-1),
              child: const Text('پٹی اوپر'),
            ),
            OutlinedButton(
              onPressed: () => widget.onBandMove(1),
              child: const Text('پٹی نیچے'),
            ),
            TextButton(
              onPressed: widget.onDelete,
              child: const Text('یہ حصہ حذف',
                  style: TextStyle(color: Colors.red)),
            ),
            TextButton(
              onPressed: widget.onBandDelete,
              child: const Text('پوری پٹی حذف',
                  style: TextStyle(color: Colors.red)),
            ),
          ],
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

// ===========================================================================
//  اسکرینیں
// ===========================================================================

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData icon, String label, Widget page) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: SizedBox(
            width: double.infinity,
            height: 90,
            child: FilledButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => page),
              ),
              icon: Icon(icon, size: 36),
              label: Text(label, style: const TextStyle(fontSize: 24)),
            ),
          ),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('راہگیر پی ڈی ایف کری ایٹر')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            btn(Icons.newspaper, 'اخبار بنائیں', const NewspaperScreen()),
            btn(Icons.menu_book, 'کتاب بنائیں', const BookScreen()),
            btn(Icons.campaign, 'پوسٹر / اشتہار', const PosterScreen()),
          ],
        ),
      ),
    );
  }
}

class PreviewScreen extends StatelessWidget {
  const PreviewScreen({
    super.key,
    required this.fileName,
    required this.maker,
  });

  final String fileName;
  final Future<Uint8List> Function() maker;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('پیش منظر اور محفوظ کریں')),
      body: PdfPreview(
        build: (_) => maker(),
        pdfFileName: fileName,
        canChangePageFormat: false,
        canChangeOrientation: false,
        canDebug: false,
      ),
    );
  }
}

// ---------------------------- اخبار اسکرین --------------------------------

class NewspaperScreen extends StatefulWidget {
  const NewspaperScreen({super.key});

  @override
  State<NewspaperScreen> createState() => _NewspaperScreenState();
}

class _NewspaperScreenState extends State<NewspaperScreen> {
  String sizeKey = newspaperSizes.keys.first;
  Paper paper = makeTemplate(0);
  int? selBand;
  int? selBlock;
  bool selMast = false;
  bool exporting = false;
  bool fitted = false;
  final GlobalKey pageKey = GlobalKey();
  final TransformationController tc = TransformationController();

  @override
  void dispose() {
    tc.dispose();
    super.dispose();
  }

  void _refresh() => setState(() {});

  void _deselect() => setState(() {
        selBand = null;
        selBlock = null;
        selMast = false;
      });

  void _select(int b, int i) => setState(() {
        selBand = b;
        selBlock = i;
        selMast = false;
      });

  void _selectMast() => setState(() {
        selBand = null;
        selBlock = null;
        selMast = true;
      });

  void _moveBlock(int d) {
    final row = paper.rows[selBand!].blocks;
    final i = selBlock!;
    final j = i + d;
    if (j < 0 || j >= row.length) return;
    final t = row[i];
    row[i] = row[j];
    row[j] = t;
    setState(() => selBlock = j);
  }

  void _moveBand(int d) {
    final i = selBand!;
    final j = i + d;
    if (j < 0 || j >= paper.rows.length) return;
    final t = paper.rows[i];
    paper.rows[i] = paper.rows[j];
    paper.rows[j] = t;
    setState(() => selBand = j);
  }

  void _deleteBlock() {
    final band = paper.rows[selBand!];
    band.blocks.removeAt(selBlock!);
    if (band.blocks.isEmpty) paper.rows.removeAt(selBand!);
    _deselect();
  }

  void _deleteBand() {
    paper.rows.removeAt(selBand!);
    _deselect();
  }

  void _addHere(Block nb) {
    final band = paper.rows[selBand!];
    band.blocks.add(nb);
    setState(() => selBlock = band.blocks.length - 1);
  }

  void _addBandAfter(Block nb) {
    final at = selBand == null ? paper.rows.length : selBand! + 1;
    paper.rows.insert(at, Band(flex: 3, blocks: [nb]));
    setState(() {
      selBand = at;
      selBlock = 0;
      selMast = false;
    });
  }

  void _pickTemplate() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'نمونہ منتخب کریں (موجودہ صفحہ مٹ جائے گا)',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ),
            for (var i = 0; i < templateNames.length; i++)
              ListTile(
                leading: const Icon(Icons.newspaper),
                title: Text(templateNames[i]),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() {
                    paper = makeTemplate(i);
                    selBand = null;
                    selBlock = null;
                    selMast = false;
                  });
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _export() async {
    setState(() {
      selBand = null;
      selBlock = null;
      selMast = false;
      exporting = true;
    });
    await GoogleFonts.pendingFonts();
    await Future<void>.delayed(const Duration(milliseconds: 500));
    await WidgetsBinding.instance.endOfFrame;

    Uint8List? png;
    try {
      final boundary =
          pageKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final ui.Image img = await boundary.toImage(pixelRatio: 2.0);
      final ByteData? bd = await img.toByteData(format: ui.ImageByteFormat.png);
      png = bd?.buffer.asUint8List();
    } catch (_) {
      png = null;
    }
    if (!mounted) return;
    setState(() => exporting = false);

    if (png == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('صفحہ تیار نہیں ہو سکا، دوبارہ کوشش کریں')),
      );
      return;
    }
    final bytes = png;
    final fmt = newspaperSizes[sizeKey]!;
    openPreview(context, 'akhbar.pdf', () => pngToPdf(bytes, fmt));
  }

  Widget _pagePanel() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const Text(
          'اخبار کے صفحے کی ترتیب',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        const Text(
          'کسی خبر، تصویر یا اخبار کے نام پر ٹیپ کریں تاکہ اسے بدل سکیں۔ دو انگلیوں سے صفحہ بڑا چھوٹا کریں۔',
        ),
        const SizedBox(height: 12),
        SizeDropdown(
          sizes: newspaperSizes,
          value: sizeKey,
          onChanged: (v) => setState(() => sizeKey = v),
        ),
        OutlinedButton.icon(
          onPressed: _selectMast,
          icon: const Icon(Icons.title),
          label: const Text('اخبار کا نام اور پیشانی بدلیں'),
        ),
        const SizedBox(height: 12),
        const Text('نئی پٹی شامل کریں:'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          children: [
            ActionChip(
              label: const Text('خبر'),
              onPressed: () => _addBandAfter(newStory(6, cols: 4)),
            ),
            ActionChip(
              label: const Text('تصویر'),
              onPressed: () => _addBandAfter(newPhoto(6)),
            ),
            ActionChip(
              label: const Text('اشتہار'),
              onPressed: () => _addBandAfter(newAd(6)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _panel() {
    if (selMast) {
      return MastEditor(
        key: const ValueKey('mast'),
        mast: paper.m,
        onChanged: _refresh,
        onClose: _deselect,
      );
    }
    final sb = selBand;
    final si = selBlock;
    if (sb != null &&
        si != null &&
        sb < paper.rows.length &&
        si < paper.rows[sb].blocks.length) {
      final band = paper.rows[sb];
      return BlockEditor(
        key: ValueKey('b$sb-$si-${paper.hashCode}'),
        block: band.blocks[si],
        band: band,
        cols: paper.cols,
        onChanged: _refresh,
        onClose: _deselect,
        onDelete: _deleteBlock,
        onMove: _moveBlock,
        onAddHere: _addHere,
        onBandMove: _moveBand,
        onBandDelete: _deleteBand,
        onAddBand: _addBandAfter,
      );
    }
    return _pagePanel();
  }

  @override
  Widget build(BuildContext context) {
    final fmt = newspaperSizes[sizeKey]!;
    final ratio = fmt.height / fmt.width;

    return Scaffold(
      appBar: AppBar(
        title: const Text('اخبار'),
        actions: [
          IconButton(
            tooltip: 'نمونہ',
            icon: const Icon(Icons.dashboard_customize),
            onPressed: _pickTemplate,
          ),
          IconButton(
            tooltip: 'PDF بنائیں',
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: _export,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            flex: 5,
            child: LayoutBuilder(
              builder: (context, cons) {
                if (!fitted) {
                  fitted = true;
                  final s = cons.maxWidth / kPageW;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    tc.value = Matrix4.diagonal3Values(s, s, 1);
                  });
                }
                return ColoredBox(
                  color: Colors.grey.shade400,
                  child: InteractiveViewer(
                    transformationController: tc,
                    constrained: false,
                    minScale: 0.1,
                    maxScale: 5,
                    boundaryMargin: const EdgeInsets.all(60),
                    child: RepaintBoundary(
                      key: pageKey,
                      child: PaperView(
                        paper: paper,
                        ratio: ratio,
                        selBand: selBand,
                        selBlock: selBlock,
                        selMast: selMast,
                        export: exporting,
                        onBlock: _select,
                        onMast: _selectMast,
                        onEmpty: _deselect,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const Divider(height: 1),
          Expanded(flex: 5, child: _panel()),
        ],
      ),
    );
  }
}

// ---------------------------- کتاب اسکرین --------------------------------

class BookScreen extends StatefulWidget {
  const BookScreen({super.key});

  @override
  State<BookScreen> createState() => _BookScreenState();
}

class _BookScreenState extends State<BookScreen> {
  final title = TextEditingController();
  final author = TextEditingController();
  final text = TextEditingController();
  String size = bookSizes.keys.first;
  double fontSize = 14;
  double lineSpacing = 4;
  bool border = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('کتاب')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          urduField(title, 'کتاب کا نام'),
          urduField(author, 'مصنف کا نام'),
          urduField(text, 'تحریر (نیا باب: "# باب کا نام")', lines: 12),
          SizeDropdown(
            sizes: bookSizes,
            value: size,
            onChanged: (v) => setState(() => size = v),
          ),
          Text('تحریر کا سائز: ${fontSize.round()}'),
          Slider(
            value: fontSize,
            min: 10,
            max: 24,
            divisions: 14,
            onChanged: (v) => setState(() => fontSize = v),
          ),
          Text('لائنوں کے درمیان فاصلہ: ${lineSpacing.round()}'),
          Slider(
            value: lineSpacing,
            min: 0,
            max: 12,
            divisions: 12,
            onChanged: (v) => setState(() => lineSpacing = v),
          ),
          SwitchListTile(
            title: const Text('ہر صفحے پر بارڈر'),
            value: border,
            onChanged: (v) => setState(() => border = v),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => openPreview(
              context,
              'kitab.pdf',
              () => buildBook(
                BookData(
                  title: title.text,
                  author: author.text,
                  text: text.text,
                  format: bookSizes[size]!,
                  fontSize: fontSize,
                  lineSpacing: lineSpacing,
                  border: border,
                ),
              ),
            ),
            icon: const Icon(Icons.picture_as_pdf),
            label: const Text('کتاب PDF بنائیں'),
          ),
        ],
      ),
    );
  }
}

// ---------------------------- پوسٹر اسکرین -------------------------------

class PosterScreen extends StatefulWidget {
  const PosterScreen({super.key});

  @override
  State<PosterScreen> createState() => _PosterScreenState();
}

class _PosterScreenState extends State<PosterScreen> {
  final title = TextEditingController();
  final subtitle = TextEditingController();
  final body = TextEditingController();
  final contact = TextEditingController();
  String size = posterSizes.keys.first;
  int template = 0;
  bool border = true;
  Uint8List? image;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('پوسٹر / اشتہار')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          urduField(title, 'بڑی سرخی'),
          urduField(subtitle, 'ذیلی سرخی'),
          urduField(body, 'تفصیل', lines: 5),
          urduField(contact, 'فون نمبر / پتہ'),
          SizeDropdown(
            sizes: posterSizes,
            value: size,
            onChanged: (v) => setState(() => size = v),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: DropdownButtonFormField<int>(
              value: template,
              decoration: const InputDecoration(
                labelText: 'نمونہ (رنگ)',
                border: OutlineInputBorder(),
              ),
              items: [
                for (var i = 0; i < posterTemplates.length; i++)
                  DropdownMenuItem(
                    value: i,
                    child: Text(posterTemplates[i].name),
                  ),
              ],
              onChanged: (v) => setState(() => template = v ?? 0),
            ),
          ),
          SwitchListTile(
            title: const Text('بارڈر'),
            value: border,
            onChanged: (v) => setState(() => border = v),
          ),
          OutlinedButton.icon(
            onPressed: () async {
              final b = await pickImage();
              if (b != null) setState(() => image = b);
            },
            icon: const Icon(Icons.image),
            label: Text(image == null ? 'تصویر شامل کریں' : 'تصویر شامل ہو گئی ✓'),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => openPreview(
              context,
              'poster.pdf',
              () => buildPoster(
                PosterData(
                  title: title.text,
                  subtitle: subtitle.text,
                  body: body.text,
                  contact: contact.text,
                  format: posterSizes[size]!,
                  template: template,
                  border: border,
                  image: image,
                ),
              ),
            ),
            icon: const Icon(Icons.picture_as_pdf),
            label: const Text('پوسٹر PDF بنائیں'),
          ),
        ],
      ),
    );
  }
}
