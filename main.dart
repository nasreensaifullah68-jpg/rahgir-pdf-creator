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
//  راہگیر پی ڈی ایف کری ایٹر  (ورژن 2)
//  اخبار: کئی صفحے، 8 کالم، رنگین پیشانی، سیکشن پٹیاں، کالم نگار، اشتہار
//  کتاب / پوسٹر
// ---------------------------------------------------------------------------

void main() => runApp(const RahgirApp());

const Color kGreen = Color(0xFF1B5E20);
const Color kDarkGreen = Color(0xFF0B3D1A);
const Color kBg = Color(0xFFF4F7F2);

const List<Color> kPalette = [
  Colors.black,
  Color(0xFFC62828),
  Color(0xFF1B5E20),
  Color(0xFF0D47A1),
  Color(0xFF6A1B9A),
  Color(0xFFEF6C00),
];

class RahgirApp extends StatelessWidget {
  const RahgirApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'راہگیر پی ڈی ایف کری ایٹر',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: kGreen,
        useMaterial3: true,
        scaffoldBackgroundColor: kBg,
        textTheme: GoogleFonts.notoNaskhArabicTextTheme(),
        appBarTheme: const AppBarTheme(
          centerTitle: true,
          backgroundColor: kGreen,
          foregroundColor: Colors.white,
        ),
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
//  عام چیزیں
// ===========================================================================

const double mm = PdfPageFormat.mm;
const pw.TextDirection rtl = pw.TextDirection.rtl;
const double kPageW = 1000.0;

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
        filled: true,
        fillColor: Colors.white,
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
        filled: true,
        fillColor: Colors.white,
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

Widget colorRow(String label, Color current, ValueChanged<Color> onPick) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Text(label),
        const SizedBox(width: 10),
        for (final c in kPalette)
          GestureDetector(
            onTap: () => onPick(c),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: c,
                shape: BoxShape.circle,
                border: Border.all(
                  width: current == c ? 3 : 1,
                  color: current == c ? Colors.blue : Colors.grey,
                ),
              ),
            ),
          ),
      ],
    ),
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
          filled: true,
          fillColor: Colors.white,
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
//  PDF بنانا: اخبار (تصویروں سے)، کتاب، پوسٹر
// ===========================================================================

Future<pw.ThemeData> _theme() async {
  final base = await PdfGoogleFonts.notoNastaliqUrduRegular();
  final bold = await PdfGoogleFonts.notoNastaliqUrduBold();
  return pw.ThemeData.withFont(base: base, bold: bold);
}

Future<Uint8List> pngsToPdf(List<Uint8List> pngs, PdfPageFormat fmt) async {
  final doc = pw.Document();
  for (final png in pngs) {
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
  }
  return doc.save();
}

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
//  اخبار کا ماڈل: اخبار -> صفحے -> پٹیاں -> حصے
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
    this.color = kGreen,
  });

  String name, tagline, date, issue, price, editor, city;
  Color color;
}

class Block {
  Block({
    this.headline = '',
    this.subhead = '',
    this.body = '',
    this.caption = '',
    this.byline = '',
    this.span = 2,
    this.bodyCols = 2,
    this.headSize = 28,
    this.bodySize = 13,
    this.dark = false,
    this.boxed = false,
    this.center = false,
    this.photo = false,
    this.fill = false,
    this.color = Colors.black,
    this.image,
    this.authorImage,
  });

  String headline, subhead, body, caption, byline;
  int span, bodyCols;
  double headSize, bodySize;
  bool dark, boxed, center, photo, fill;
  Color color;
  Uint8List? image, authorImage;

  Block copy() => Block(
        headline: headline,
        subhead: subhead,
        body: body,
        caption: caption,
        byline: byline,
        span: span,
        bodyCols: bodyCols,
        headSize: headSize,
        bodySize: bodySize,
        dark: dark,
        boxed: boxed,
        center: center,
        photo: photo,
        fill: fill,
        color: color,
        image: image,
        authorImage: authorImage,
      );
}

class Band {
  Band({this.flex = 3, required this.blocks});

  int flex;
  List<Block> blocks;

  Band copy() => Band(flex: flex, blocks: blocks.map((b) => b.copy()).toList());
}

class NPage {
  NPage({this.section = '', this.showMast = true, required this.rows});

  String section;
  bool showMast;
  List<Band> rows;

  NPage copy() => NPage(
        section: section,
        showMast: showMast,
        rows: rows.map((r) => r.copy()).toList(),
      );
}

class Paper {
  Paper({required this.m, required this.pages, this.cols = 8});

  Mast m;
  List<NPage> pages;
  int cols;
}

const String kFiller =
    'یہاں خبر کا متن لکھیں۔ یہ عبارت صرف نمونے کے طور پر رکھی گئی ہے تاکہ خبر کی جگہ اور کالم نظر آئیں۔ اس پر ٹیپ کر کے اپنی خبر لکھیں، سرخی کا سائز بدلیں اور کالم کم یا زیادہ کریں۔';

String filler(int n) => List.filled(n, kFiller).join(' ');

Block newStory(
  int span, {
  String head = 'خبر کی سرخی یہاں لکھیں',
  double hs = 26,
  int cols = 2,
  bool photo = false,
  bool dark = false,
  int n = 3,
}) {
  return Block(
    headline: head,
    body: filler(n),
    span: span,
    bodyCols: cols,
    headSize: hs,
    photo: photo,
    dark: dark,
    caption: photo ? 'تصویر کا عنوان' : '',
  );
}

Block newPhoto(int span) {
  return Block(span: span, photo: true, caption: 'تصویر کا عنوان', bodyCols: 1);
}

Block newFull(int span) {
  return Block(span: span, photo: true, fill: true, bodyCols: 1);
}

Block newSection(int span, String title, Color color) {
  return Block(
    headline: title,
    span: span,
    dark: true,
    color: color,
    center: true,
    headSize: 26,
    bodyCols: 1,
  );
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

Block newAuthor(int span) {
  return Block(
    headline: 'کالم کا عنوان',
    byline: 'کالم نگار کا نام',
    body: filler(3),
    span: span,
    bodyCols: 1,
    headSize: 20,
    bodySize: 12,
    dark: true,
    color: Colors.black,
  );
}

const List<String> templateNames = [
  'پہلا صفحہ',
  'اندرونی خبروں کا صفحہ',
  'کالم / ادارتی صفحہ',
  'پورے صفحے کا اشتہار',
  'خالی صفحہ',
];

NPage makePage(int t, Color accent) {
  switch (t) {
    case 0:
      return NPage(rows: [
        Band(flex: 4, blocks: [
          newStory(5,
              head: 'سب سے اہم خبر کی بڑی سرخی',
              hs: 46,
              cols: 3,
              photo: true,
              n: 4),
          newStory(3, head: 'دوسری اہم خبر', hs: 26, cols: 2, n: 4),
        ]),
        Band(flex: 3, blocks: [
          newStory(2, head: 'تیسری خبر', hs: 22, cols: 1, photo: true),
          newStory(2, head: 'چوتھی خبر', hs: 22, cols: 1),
          newStory(2, head: 'پانچویں خبر', hs: 22, cols: 1, photo: true),
          newStory(2, head: 'چھٹی خبر', hs: 22, cols: 1),
        ]),
        Band(flex: 3, blocks: [
          newPhoto(2),
          newStory(4,
              head: 'نمایاں خبر کی سرخی', hs: 34, cols: 3, dark: true),
          newStory(2, head: 'ساتویں خبر', hs: 22, cols: 1),
        ]),
        Band(flex: 2, blocks: [
          newAd(2),
          newStory(2, head: 'آٹھویں خبر', hs: 22, cols: 1, n: 2),
          newStory(2, head: 'نویں خبر', hs: 22, cols: 1, n: 2),
          newStory(2, head: 'دسویں خبر', hs: 22, cols: 1, n: 2),
        ]),
      ]);
    case 1:
      return NPage(section: 'ملکی خبریں', rows: [
        Band(flex: 1, blocks: [newSection(8, 'ملکی خبریں', accent)]),
        Band(flex: 3, blocks: [
          newStory(4, head: 'پہلی خبر کی سرخی', hs: 30, cols: 2, photo: true),
          newStory(2, head: 'دوسری خبر', hs: 22, cols: 1),
          newStory(2, head: 'تیسری خبر', hs: 22, cols: 1, photo: true),
        ]),
        Band(flex: 3, blocks: [
          newStory(2, head: 'چوتھی خبر', hs: 22, cols: 1, photo: true),
          newStory(2, head: 'پانچویں خبر', hs: 22, cols: 1),
          newStory(2, head: 'چھٹی خبر', hs: 22, cols: 1, photo: true),
          newStory(2, head: 'ساتویں خبر', hs: 22, cols: 1),
        ]),
        Band(flex: 3, blocks: [
          newStory(6, head: 'نمایاں خبر کی سرخی', hs: 34, cols: 4, dark: true),
          newAd(2),
        ]),
      ]);
    case 2:
      return NPage(section: 'ادارتی صفحہ', rows: [
        Band(flex: 1, blocks: [newSection(8, 'ادارتی صفحہ', accent)]),
        Band(flex: 4, blocks: [
          newAuthor(2),
          newAuthor(2),
          newAuthor(2),
          newAuthor(2),
        ]),
        Band(flex: 1, blocks: [newSection(8, 'مزید کالم', accent)]),
        Band(flex: 4, blocks: [
          newAuthor(2),
          newAuthor(2),
          newAuthor(2),
          newAuthor(2),
        ]),
      ]);
    case 3:
      return NPage(section: 'اشتہار', showMast: false, rows: [
        Band(flex: 10, blocks: [newFull(8)]),
      ]);
    default:
      return NPage(rows: [
        Band(flex: 3, blocks: [
          newStory(8, head: 'سرخی یہاں لکھیں', hs: 40, cols: 4),
        ]),
      ]);
  }
}

Paper makePaper() {
  final m = Mast(date: _today());
  return Paper(m: m, pages: [makePage(0, m.color)]);
}

// ===========================================================================
//  اخبار کے صفحے کی تصویر (اسکرین پر بھی، PDF میں بھی یہی)
// ===========================================================================

class PaperView extends StatelessWidget {
  const PaperView({
    super.key,
    required this.paper,
    required this.pageIndex,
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
  final int pageIndex;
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
    final pg = paper.pages[pageIndex];
    final bands = <Widget>[];
    for (var b = 0; b < pg.rows.length; b++) {
      final band = pg.rows[b];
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
                      padding: EdgeInsets.all(blk.fill ? 0 : 5),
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
              pg.showMast ? _masthead() : _strip(pg),
              const SizedBox(height: 4),
              ...bands,
            ],
          ),
        ),
      ),
    );
  }

  Widget _strip(NPage pg) {
    final m = paper.m;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onMast,
      child: Container(
        height: 42,
        decoration: const BoxDecoration(
          border: Border(
            top: BorderSide(width: 3),
            bottom: BorderSide(width: 1.5),
          ),
        ),
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                '${pageIndex + 1}',
                style: nast(20, bold: true, height: 1.4),
              ),
            ),
            Expanded(
              child: Center(
                child: Container(
                  color: m.color,
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: Text(
                    pg.section.isEmpty ? m.name : pg.section,
                    style: nast(20, bold: true, color: Colors.white, height: 1.6),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(m.date, style: nast(13, height: 1.4)),
            ),
          ],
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
          color: selected ? const Color(0x221565C0) : null,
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
              height: 150,
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Container(
                      margin: const EdgeInsets.all(5),
                      color: m.color,
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                m.name,
                                style: nast(72,
                                    bold: true,
                                    color: Colors.white,
                                    height: 1.5),
                              ),
                              if (m.city.isNotEmpty)
                                Text(
                                  m.city,
                                  style: nast(18,
                                      bold: true,
                                      color: Colors.white,
                                      height: 1.5),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(m.date,
                                style: nast(14, bold: true, height: 1.7)),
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

  Widget _fillImage(Block b) {
    if (b.image != null) {
      return Image.memory(
        b.image!,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        cacheWidth: 2000,
      );
    }
    if (export) return const SizedBox.shrink();
    return Container(
      color: const Color(0xFFE0E0E0),
      child: const Center(
        child: Icon(Icons.add_photo_alternate, size: 80, color: Colors.black38),
      ),
    );
  }

  Widget _content(Block b) {
    if (b.fill) return _fillImage(b);

    final kids = <Widget>[];
    if (b.headline.isNotEmpty) {
      kids.add(
        Container(
          width: double.infinity,
          color: b.dark ? b.color : null,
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
    if (b.byline.isNotEmpty || b.authorImage != null) {
      kids.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 4),
          child: Row(
            children: [
              if (b.authorImage != null)
                ClipOval(
                  child: Image.memory(
                    b.authorImage!,
                    width: 56,
                    height: 56,
                    fit: BoxFit.cover,
                    cacheWidth: 220,
                  ),
                ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  b.byline,
                  style: nast(15, bold: true, height: 1.6),
                ),
              ),
            ],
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
        colorRow('پیشانی کا رنگ', m.color, (c) {
          setState(() => m.color = c);
          widget.onChanged();
        }),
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
  late final TextEditingController by =
      TextEditingController(text: widget.block.byline);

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
        if (!b.fill) ...[
          editField(head, 'سرخی', (v) {
            b.headline = v;
            widget.onChanged();
          }),
          editField(sub, 'ذیلی سرخی', (v) {
            b.subhead = v;
            widget.onChanged();
          }),
          editField(by, 'کالم نگار / رپورٹر کا نام', (v) {
            b.byline = v;
            widget.onChanged();
          }),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final bytes = await pickImage();
                    if (bytes != null) {
                      b.authorImage = bytes;
                      touch();
                    }
                  },
                  icon: const Icon(Icons.person),
                  label: Text(
                      b.authorImage == null ? 'نام نگار کی تصویر' : 'تصویر بدلیں'),
                ),
              ),
              if (b.authorImage != null)
                IconButton(
                  onPressed: () {
                    b.authorImage = null;
                    touch();
                  },
                  icon: const Icon(Icons.delete_outline),
                ),
            ],
          ),
          const SizedBox(height: 10),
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
          sliderRow('متن کے کالم', b.bodyCols.toDouble(), 1, 5, (v) {
            b.bodyCols = v.round();
            touch();
          }),
        ],
        sliderRow('چوڑائی (صفحے کے کالم)', b.span.toDouble(), 1,
            widget.cols.toDouble(), (v) {
          b.span = v.round();
          touch();
        }),
        sliderRow('پٹی کی اونچائی', widget.band.flex.toDouble(), 1, 12, (v) {
          widget.band.flex = v.round();
          touch();
        }),
        if (!b.fill) ...[
          SwitchListTile(
            dense: true,
            title: const Text('سرخی رنگین پٹی میں'),
            value: b.dark,
            onChanged: (v) {
              b.dark = v;
              touch();
            },
          ),
          if (b.dark)
            colorRow('پٹی کا رنگ', b.color, (c) {
              b.color = c;
              touch();
            }),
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
        ],
        SwitchListTile(
          dense: true,
          title: const Text('تصویر کی جگہ'),
          value: b.photo,
          onChanged: (v) {
            b.photo = v;
            if (!v) b.fill = false;
            touch();
          },
        ),
        SwitchListTile(
          dense: true,
          title: const Text('تصویر پورے خانے میں (اشتہار)'),
          value: b.fill,
          onChanged: (v) {
            b.fill = v;
            if (v) b.photo = true;
            touch();
          },
        ),
        if (b.photo) ...[
          if (!b.fill)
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
              onPressed: () => widget.onAddBand(newStory(8, cols: 4)),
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

  Widget _card(
    BuildContext context,
    IconData icon,
    Color color,
    String title,
    String sub,
    Widget page,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
      child: Material(
        color: Colors.white,
        elevation: 3,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => page),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Icon(icon, color: Colors.white, size: 38),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        sub,
                        style: const TextStyle(
                          fontSize: 14,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_left, size: 30, color: Colors.black38),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [kDarkGreen, kGreen],
              ),
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(36),
                bottomRight: Radius.circular(36),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  const Icon(Icons.picture_as_pdf, color: Colors.white, size: 56),
                  const SizedBox(height: 8),
                  const Text(
                    'راہگیر پی ڈی ایف کری ایٹر',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'اخبار، کتاب اور اشتہار اپنے ہاتھ سے بنائیں',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.85),
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: ListView(
              children: [
                _card(
                  context,
                  Icons.newspaper,
                  kGreen,
                  'اخبار بنائیں',
                  'کئی صفحے، 8 کالم، رنگین پیشانی، کالم نگار، اشتہار',
                  const NewspaperScreen(),
                ),
                _card(
                  context,
                  Icons.menu_book,
                  const Color(0xFF0D47A1),
                  'کتاب بنائیں',
                  'سرورق، باب، صفحہ نمبر، بارڈر',
                  const BookScreen(),
                ),
                _card(
                  context,
                  Icons.campaign,
                  const Color(0xFFC62828),
                  'پوسٹر / اشتہار',
                  'رنگین نمونے، تصویر، فون نمبر کی پٹی',
                  const PosterScreen(),
                ),
              ],
            ),
          ),
        ],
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
  Paper paper = makePaper();
  int cur = 0;
  int? selBand;
  int? selBlock;
  bool selMast = false;
  bool exporting = false;
  bool fitted = false;
  double viewW = 360;
  final GlobalKey pageKey = GlobalKey();
  final TransformationController tc = TransformationController();
  final TextEditingController sectionCtl = TextEditingController();

  NPage get pg => paper.pages[cur];

  @override
  void dispose() {
    tc.dispose();
    sectionCtl.dispose();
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

  void _fit() {
    final s = viewW / kPageW;
    tc.value = Matrix4.diagonal3Values(s, s, 1);
  }

  void _goPage(int i) {
    setState(() {
      cur = i;
      selBand = null;
      selBlock = null;
      selMast = false;
      sectionCtl.text = pg.section;
    });
  }

  void _moveBlock(int d) {
    final row = pg.rows[selBand!].blocks;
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
    if (j < 0 || j >= pg.rows.length) return;
    final t = pg.rows[i];
    pg.rows[i] = pg.rows[j];
    pg.rows[j] = t;
    setState(() => selBand = j);
  }

  void _deleteBlock() {
    final band = pg.rows[selBand!];
    band.blocks.removeAt(selBlock!);
    if (band.blocks.isEmpty) pg.rows.removeAt(selBand!);
    _deselect();
  }

  void _deleteBand() {
    pg.rows.removeAt(selBand!);
    _deselect();
  }

  void _addHere(Block nb) {
    final band = pg.rows[selBand!];
    band.blocks.add(nb);
    setState(() => selBlock = band.blocks.length - 1);
  }

  void _addBandAfter(Block nb, [int flex = 3]) {
    final at = selBand == null ? pg.rows.length : selBand! + 1;
    pg.rows.insert(at, Band(flex: flex, blocks: [nb]));
    setState(() {
      selBand = at;
      selBlock = 0;
      selMast = false;
    });
  }

  void _dupPage() {
    paper.pages.insert(cur + 1, pg.copy());
    _goPage(cur + 1);
  }

  void _delPage() {
    if (paper.pages.length < 2) return;
    paper.pages.removeAt(cur);
    _goPage(cur >= paper.pages.length ? paper.pages.length - 1 : cur);
  }

  void _pickTemplate(bool newPage) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  newPage
                      ? 'نئے صفحے کا نمونہ منتخب کریں'
                      : 'اس صفحے کا نمونہ منتخب کریں (صفحہ مٹ جائے گا)',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              for (var i = 0; i < templateNames.length; i++)
                ListTile(
                  leading: const Icon(Icons.newspaper, color: kGreen),
                  title: Text(templateNames[i]),
                  onTap: () {
                    Navigator.pop(ctx);
                    final np = makePage(i, paper.m.color);
                    if (newPage) {
                      paper.pages.insert(cur + 1, np);
                      _goPage(cur + 1);
                    } else {
                      paper.pages[cur] = np;
                      _goPage(cur);
                    }
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _export() async {
    final keep = cur;
    setState(() {
      selBand = null;
      selBlock = null;
      selMast = false;
      exporting = true;
    });
    await GoogleFonts.pendingFonts();

    final pngs = <Uint8List>[];
    try {
      for (var i = 0; i < paper.pages.length; i++) {
        setState(() => cur = i);
        await Future<void>.delayed(const Duration(milliseconds: 450));
        await WidgetsBinding.instance.endOfFrame;
        final boundary = pageKey.currentContext!.findRenderObject()
            as RenderRepaintBoundary;
        final ui.Image img = await boundary.toImage(pixelRatio: 1.6);
        final ByteData? bd =
            await img.toByteData(format: ui.ImageByteFormat.png);
        if (bd == null) throw Exception('png');
        pngs.add(bd.buffer.asUint8List());
      }
    } catch (_) {
      pngs.clear();
    }
    if (!mounted) return;
    setState(() {
      exporting = false;
      cur = keep;
    });

    if (pngs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('صفحے تیار نہیں ہو سکے، دوبارہ کوشش کریں')),
      );
      return;
    }
    final fmt = newspaperSizes[sizeKey]!;
    openPreview(context, 'akhbar.pdf', () => pngsToPdf(pngs, fmt));
  }

  Widget _pagePanel() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Text(
          'صفحہ ${cur + 1} / ${paper.pages.length}',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        const Text(
          'کسی خبر، تصویر یا اخبار کے نام پر ٹیپ کریں تاکہ اسے بدل سکیں۔ دو انگلیوں سے صفحہ بڑا چھوٹا کریں۔',
        ),
        const SizedBox(height: 12),
        SizeDropdown(
          sizes: newspaperSizes,
          value: sizeKey,
          onChanged: (v) => setState(() => sizeKey = v),
        ),
        editField(sectionCtl, 'اس صفحے کا نام (سیکشن)', (v) {
          pg.section = v;
          _refresh();
        }),
        SwitchListTile(
          dense: true,
          title: const Text('اس صفحے پر اخبار کی پوری پیشانی'),
          value: pg.showMast,
          onChanged: (v) {
            pg.showMast = v;
            _refresh();
          },
        ),
        OutlinedButton.icon(
          onPressed: _selectMast,
          icon: const Icon(Icons.title),
          label: const Text('اخبار کا نام، رنگ اور پیشانی بدلیں'),
        ),
        const SizedBox(height: 12),
        const Text('نئی پٹی شامل کریں:'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            ActionChip(
              label: const Text('خبر'),
              onPressed: () => _addBandAfter(newStory(8, cols: 4)),
            ),
            ActionChip(
              label: const Text('تصویر'),
              onPressed: () => _addBandAfter(newPhoto(8)),
            ),
            ActionChip(
              label: const Text('سیکشن پٹی'),
              onPressed: () => _addBandAfter(
                newSection(8, 'سیکشن کا نام', paper.m.color),
                1,
              ),
            ),
            ActionChip(
              label: const Text('کالم نگار'),
              onPressed: () => _addBandAfter(newAuthor(2)),
            ),
            ActionChip(
              label: const Text('اشتہار'),
              onPressed: () => _addBandAfter(newAd(8)),
            ),
            ActionChip(
              label: const Text('پورا اشتہاری خانہ'),
              onPressed: () => _addBandAfter(newFull(8), 6),
            ),
          ],
        ),
        const SizedBox(height: 14),
        const Text('صفحات:'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            OutlinedButton(
              onPressed: () => _pickTemplate(false),
              child: const Text('اس صفحے کا نمونہ بدلیں'),
            ),
            OutlinedButton(
              onPressed: _dupPage,
              child: const Text('صفحے کی نقل'),
            ),
            if (paper.pages.length > 1)
              TextButton(
                onPressed: _delPage,
                child: const Text('یہ صفحہ حذف',
                    style: TextStyle(color: Colors.red)),
              ),
          ],
        ),
        const SizedBox(height: 20),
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
        sb < pg.rows.length &&
        si < pg.rows[sb].blocks.length) {
      final band = pg.rows[sb];
      final blk = band.blocks[si];
      return BlockEditor(
        key: ValueKey('b$cur-${identityHashCode(blk)}'),
        block: blk,
        band: band,
        cols: paper.cols,
        onChanged: _refresh,
        onClose: _deselect,
        onDelete: _deleteBlock,
        onMove: _moveBlock,
        onAddHere: _addHere,
        onBandMove: _moveBand,
        onBandDelete: _deleteBand,
        onAddBand: (b) => _addBandAfter(b),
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
            tooltip: 'پورا صفحہ',
            icon: const Icon(Icons.fit_screen),
            onPressed: _fit,
          ),
          IconButton(
            tooltip: 'نمونہ',
            icon: const Icon(Icons.dashboard_customize),
            onPressed: () => _pickTemplate(false),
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
                viewW = cons.maxWidth;
                if (!fitted) {
                  fitted = true;
                  WidgetsBinding.instance.addPostFrameCallback((_) => _fit());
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
                        pageIndex: cur,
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
          Container(
            color: Colors.white,
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              children: [
                for (var i = 0; i < paper.pages.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Text('صفحہ ${i + 1}'),
                      selected: i == cur,
                      onSelected: (_) => _goPage(i),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ActionChip(
                    avatar: const Icon(Icons.add, size: 18),
                    label: const Text('نیا صفحہ'),
                    onPressed: () => _pickTemplate(true),
                  ),
                ),
              ],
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
                filled: true,
                fillColor: Colors.white,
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
