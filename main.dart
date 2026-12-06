import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

// ---------------------------------------------------------------------------
//  राहगीर PDF क्रिएटर
//  तीन बटन: अखबार / किताब / पोस्टर (इश्तिहार)
// ---------------------------------------------------------------------------

void main() => runApp(const RahgirApp());

class RahgirApp extends StatelessWidget {
  const RahgirApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'राहगीर PDF क्रिएटर',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF1B5E20),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}

// ===========================================================================
//  साइज़ और पेज फ़ॉर्मेट
// ===========================================================================

const double mm = PdfPageFormat.mm;
const pw.TextDirection rtl = pw.TextDirection.rtl;

final Map<String, PdfPageFormat> newspaperSizes = {
  'ब्रॉडशीट (380×578 मिमी)': PdfPageFormat(380 * mm, 578 * mm),
  'टैब्लॉयड (280×430 मिमी)': PdfPageFormat(280 * mm, 430 * mm),
  'A3': PdfPageFormat.a3,
  'A4': PdfPageFormat.a4,
};

final Map<String, PdfPageFormat> bookSizes = {
  'A5': PdfPageFormat.a5,
  'A4': PdfPageFormat.a4,
  'B5 (176×250 मिमी)': PdfPageFormat(176 * mm, 250 * mm),
  'पॉकेट (110×178 मिमी)': PdfPageFormat(110 * mm, 178 * mm),
};

final Map<String, PdfPageFormat> posterSizes = {
  'A4': PdfPageFormat.a4,
  'A3': PdfPageFormat.a3,
  'A2 (420×594 मिमी)': PdfPageFormat(420 * mm, 594 * mm),
  'A1 (594×841 मिमी)': PdfPageFormat(594 * mm, 841 * mm),
};

// ===========================================================================
//  PDF बनाने का हिस्सा
// ===========================================================================

Future<pw.ThemeData> _theme() async {
  // पहली बार इंटरनेट चाहिए (फ़ॉन्ट डाउनलोड होते हैं)
  final base = await PdfGoogleFonts.notoNastaliqUrduRegular();
  final bold = await PdfGoogleFonts.notoNastaliqUrduBold();
  final hindi = await PdfGoogleFonts.notoSansDevanagariRegular();
  return pw.ThemeData.withFont(base: base, bold: bold, fontFallback: [hindi]);
}

List<String> _splitColumns(String text, int n) {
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

// ---------------------------- अखबार ---------------------------------------

class NewspaperData {
  NewspaperData({
    required this.name,
    required this.date,
    required this.price,
    required this.headline,
    required this.body,
    required this.columns,
    required this.format,
    required this.border,
    this.image,
  });

  final String name, date, price, headline, body;
  final int columns;
  final PdfPageFormat format;
  final bool border;
  final Uint8List? image;
}

Future<Uint8List> buildNewspaper(NewspaperData d) async {
  final doc = pw.Document(theme: await _theme());
  final s = d.format.width / PdfPageFormat.a4.width;
  final bodySize = 10.5 + (s - 1) * 2.0;
  final cols = _splitColumns(d.body, d.columns);
  final img = d.image == null ? null : pw.MemoryImage(d.image!);

  final colWidgets = <pw.Widget>[];
  for (var i = 0; i < cols.length; i++) {
    colWidgets.add(
      pw.Expanded(
        child: pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 4),
          decoration: i == 0
              ? null
              : const pw.BoxDecoration(
                  border: pw.Border(right: pw.BorderSide(width: 0.8)),
                ),
          child: pw.ClipRect(
            child: pw.Text(
              cols[i],
              textDirection: rtl,
              textAlign: pw.TextAlign.justify,
              style: pw.TextStyle(fontSize: bodySize, lineSpacing: 3),
            ),
          ),
        ),
      ),
    );
  }

  doc.addPage(
    pw.Page(
      pageFormat: d.format,
      margin: const pw.EdgeInsets.all(12 * mm),
      build: (ctx) {
        final inner = pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Center(
              child: pw.Text(
                d.name,
                textDirection: rtl,
                style: pw.TextStyle(
                  fontSize: 40 * s,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(vertical: 3),
              decoration: const pw.BoxDecoration(
                border: pw.Border(
                  top: pw.BorderSide(width: 1.5),
                  bottom: pw.BorderSide(width: 1.5),
                ),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(d.date,
                      textDirection: rtl,
                      style: pw.TextStyle(fontSize: 11 * s)),
                  pw.Text(d.price,
                      textDirection: rtl,
                      style: pw.TextStyle(fontSize: 11 * s)),
                ],
              ),
            ),
            pw.SizedBox(height: 8),
            if (d.headline.isNotEmpty)
              pw.Center(
                child: pw.Text(
                  d.headline,
                  textDirection: rtl,
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    fontSize: 26 * s,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            if (img != null) ...[
              pw.SizedBox(height: 6),
              pw.SizedBox(
                height: 80 * mm * s,
                child: pw.ClipRect(
                  child: pw.Image(img, fit: pw.BoxFit.cover),
                ),
              ),
            ],
            pw.SizedBox(height: 8),
            pw.Expanded(
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                // उर्दू में पहला कॉलम दाईं तरफ़ होता है
                children: colWidgets.reversed.toList(),
              ),
            ),
          ],
        );

        return pw.Container(
          padding: const pw.EdgeInsets.all(8),
          decoration: d.border
              ? pw.BoxDecoration(border: pw.Border.all(width: 2))
              : null,
          child: inner,
        );
      },
    ),
  );
  return doc.save();
}

// ----------------------------- किताब --------------------------------------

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

  // सरवरक़ (कवर) पेज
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

  // अंदर के सफ़े: "# " से शुरू होने वाली लाइन = नया बाब (chapter)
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

// ----------------------------- पोस्टर -------------------------------------

class PosterTemplate {
  PosterTemplate(this.name, String bg, String fg, String accent)
      : bg = PdfColor.fromHex(bg),
        fg = PdfColor.fromHex(fg),
        accent = PdfColor.fromHex(accent);

  final String name;
  final PdfColor bg, fg, accent;
}

final List<PosterTemplate> posterTemplates = [
  PosterTemplate('हरा (जलसा / दीन)', '#F1F8E9', '#1B1B1B', '#1B5E20'),
  PosterTemplate('नीला (तालीम)', '#E3F2FD', '#102027', '#0D47A1'),
  PosterTemplate('लाल (शादी)', '#FFF3E0', '#3E2723', '#B71C1C'),
  PosterTemplate('काला-सुनहरा (दुकान)', '#111111', '#F5F5F5', '#FFC107'),
  PosterTemplate('सादा सफ़ेद', '#FFFFFF', '#000000', '#333333'),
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
//  स्क्रीनें
// ===========================================================================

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
          labelText: 'साइज़',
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
              label: Text(label, style: const TextStyle(fontSize: 22)),
            ),
          ),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('राहगीर PDF क्रिएटर')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            btn(Icons.newspaper, 'अखबार बनाएं', const NewspaperScreen()),
            btn(Icons.menu_book, 'किताब बनाएं', const BookScreen()),
            btn(Icons.campaign, 'पोस्टर / इश्तिहार', const PosterScreen()),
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
      appBar: AppBar(title: const Text('प्रीव्यू और सेव')),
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

// ---------------------------- अखबार स्क्रीन -------------------------------

class NewspaperScreen extends StatefulWidget {
  const NewspaperScreen({super.key});

  @override
  State<NewspaperScreen> createState() => _NewspaperScreenState();
}

class _NewspaperScreenState extends State<NewspaperScreen> {
  final name = TextEditingController(text: 'روزنامہ راہگیر');
  final date = TextEditingController(text: _today());
  final price = TextEditingController(text: 'قیمت: 20 روپے');
  final headline = TextEditingController();
  final body = TextEditingController();
  String size = newspaperSizes.keys.first;
  double columns = 4;
  bool border = true;
  Uint8List? image;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('अखबार')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          urduField(name, 'अखबार का नाम'),
          urduField(date, 'तारीख'),
          urduField(price, 'क़ीमत'),
          urduField(headline, 'सुर्ख़ी'),
          urduField(body, 'ख़बर का मतन', lines: 10),
          SizeDropdown(
            sizes: newspaperSizes,
            value: size,
            onChanged: (v) => setState(() => size = v),
          ),
          Text('कॉलम: ${columns.round()}'),
          Slider(
            value: columns,
            min: 2,
            max: 8,
            divisions: 6,
            onChanged: (v) => setState(() => columns = v),
          ),
          SwitchListTile(
            title: const Text('बॉर्डर'),
            value: border,
            onChanged: (v) => setState(() => border = v),
          ),
          OutlinedButton.icon(
            onPressed: () async {
              final b = await pickImage();
              if (b != null) setState(() => image = b);
            },
            icon: const Icon(Icons.image),
            label: Text(image == null ? 'फ़ोटो जोड़ें' : 'फ़ोटो जुड़ गई ✓'),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => openPreview(
              context,
              'akhbar.pdf',
              () => buildNewspaper(
                NewspaperData(
                  name: name.text,
                  date: date.text,
                  price: price.text,
                  headline: headline.text,
                  body: body.text,
                  columns: columns.round(),
                  format: newspaperSizes[size]!,
                  border: border,
                  image: image,
                ),
              ),
            ),
            icon: const Icon(Icons.picture_as_pdf),
            label: const Text('अखबार PDF बनाएं'),
          ),
        ],
      ),
    );
  }
}

// ---------------------------- किताब स्क्रीन --------------------------------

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
      appBar: AppBar(title: const Text('किताब')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          urduField(title, 'किताब का नाम'),
          urduField(author, 'मुसन्निफ़ का नाम'),
          urduField(text, 'तहरीर (नया बाब: "# बाब का नाम")', lines: 12),
          SizeDropdown(
            sizes: bookSizes,
            value: size,
            onChanged: (v) => setState(() => size = v),
          ),
          Text('तहरीर का साइज़: ${fontSize.round()}'),
          Slider(
            value: fontSize,
            min: 10,
            max: 24,
            divisions: 14,
            onChanged: (v) => setState(() => fontSize = v),
          ),
          Text('लाइनों के बीच फ़ासला: ${lineSpacing.round()}'),
          Slider(
            value: lineSpacing,
            min: 0,
            max: 12,
            divisions: 12,
            onChanged: (v) => setState(() => lineSpacing = v),
          ),
          SwitchListTile(
            title: const Text('हर सफ़े पर बॉर्डर'),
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
            label: const Text('किताब PDF बनाएं'),
          ),
        ],
      ),
    );
  }
}

// ---------------------------- पोस्टर स्क्रीन -------------------------------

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
      appBar: AppBar(title: const Text('पोस्टर / इश्तिहार')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          urduField(title, 'बड़ी सुर्ख़ी'),
          urduField(subtitle, 'उप-सुर्ख़ी'),
          urduField(body, 'तफ़सील', lines: 5),
          urduField(contact, 'फ़ोन नंबर / पता'),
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
                labelText: 'नमूना (रंग)',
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
            title: const Text('बॉर्डर'),
            value: border,
            onChanged: (v) => setState(() => border = v),
          ),
          OutlinedButton.icon(
            onPressed: () async {
              final b = await pickImage();
              if (b != null) setState(() => image = b);
            },
            icon: const Icon(Icons.image),
            label: Text(image == null ? 'फ़ोटो जोड़ें' : 'फ़ोटो जुड़ गई ✓'),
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
            label: const Text('पोस्टर PDF बनाएं'),
          ),
        ],
      ),
    );
  }
}
