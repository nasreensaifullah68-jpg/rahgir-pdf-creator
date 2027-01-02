import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

// ---------------------------------------------------------------------------
//  راہگیر پی ڈی ایف کری ایٹر  (ورژن 3)
//  اردو نیوز پیپر پبلشنگ: پروجیکٹ سیو، 6 کالم، خبروں کا ذخیرہ، آٹو لے آؤٹ،
//  پرنٹ PDF / سوشل میڈیا PDF / PNG / JPG، شیئرنگ، کتاب، پوسٹر
// ---------------------------------------------------------------------------

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  loadCustomColors();
  try {
    await loadCustomFonts();
  } catch (_) {}
  runApp(const RahgirApp());
}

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

const List<Color> kBgPalette = [
  Colors.white,
  Color(0xFFFFF59D),
  Color(0xFFC8E6C9),
  Color(0xFFBBDEFB),
  Color(0xFFFFCCBC),
  Color(0xFF212121),
];

class RahgirApp extends StatelessWidget {
  const RahgirApp({super.key});

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
    const pad = EdgeInsets.symmetric(horizontal: 18, vertical: 14);
    return MaterialApp(
      title: 'RAHGEER PDF Creator',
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
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(shape: shape, padding: pad),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(shape: shape, padding: pad),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(shape: shape),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: UpdateGate(child: child ?? const SizedBox.shrink()),
      ),
      home: const HomeScreen(),
    );
  }
}

// ===========================================================================
//  اپڈیٹ کی جانچ (نیا ورژن آئے تو پوری اسکرین پر اپڈیٹ لازمی)
// ===========================================================================

const int kBuild = int.fromEnvironment('BUILD_NUMBER', defaultValue: 0);
const String kRepo = 'nasreensaifullah68-jpg/rahgir-pdf-creator';

class UpdateInfo {
  UpdateInfo(this.build, this.url, this.notes);
  final int build;
  final String url, notes;
}

Future<UpdateInfo?> checkUpdate() async {
  if (kBuild <= 0) return null;
  final c = HttpClient()..connectionTimeout = const Duration(seconds: 6);
  try {
    final req = await c.getUrl(
      Uri.parse('https://api.github.com/repos/$kRepo/releases/latest'),
    );
    req.headers.set('User-Agent', 'rahgir-app');
    req.headers.set('Accept', 'application/vnd.github+json');
    final res = await req.close().timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) return null;
    final body = await res.transform(utf8.decoder).join();
    final j = jsonDecode(body) as Map<String, dynamic>;
    final tag = (j['tag_name'] ?? '').toString();
    final n = int.tryParse(tag.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    var url = (j['html_url'] ?? '').toString();
    final assets = j['assets'];
    if (assets is List && assets.isNotEmpty) {
      final u = (assets.first as Map)['browser_download_url'];
      if (u is String && u.isNotEmpty) url = u;
    }
    if (n > kBuild) return UpdateInfo(n, url, (j['body'] ?? '').toString());
  } catch (_) {
    // انٹرنیٹ نہ ہو تو ایپ معمول کے مطابق چلے
  } finally {
    c.close(force: true);
  }
  return null;
}

class UpdateGate extends StatefulWidget {
  const UpdateGate({super.key, required this.child});
  final Widget child;

  @override
  State<UpdateGate> createState() => _UpdateGateState();
}

class _UpdateGateState extends State<UpdateGate> {
  UpdateInfo? info;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final r = await checkUpdate();
    if (mounted && r != null) setState(() => info = r);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (info != null)
          Positioned.fill(
            child: UpdateScreen(info: info!, onRecheck: _check),
          ),
      ],
    );
  }
}

class UpdateScreen extends StatelessWidget {
  const UpdateScreen({super.key, required this.info, required this.onRecheck});
  final UpdateInfo info;
  final VoidCallback onRecheck;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF062B0E), Color(0xFF1B5E20)],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.system_update, color: Colors.white, size: 90),
                const SizedBox(height: 20),
                const Text(
                  'نیا ورژن دستیاب ہے',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'نسخہ ${info.build}',
                  style: const TextStyle(color: Colors.amber, fontSize: 20),
                ),
                const SizedBox(height: 14),
                const Text(
                  'ایپ استعمال کرنے سے پہلے اسے اپڈیٹ کرنا ضروری ہے۔ نیچے والے بٹن سے فائل ڈاؤن لوڈ کریں، پھر اسے کھول کر انسٹال کر لیں۔',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 16, height: 1.9),
                ),
                const SizedBox(height: 30),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.amber,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 30, vertical: 16),
                  ),
                  onPressed: () async {
                    try {
                      await launchUrl(
                        Uri.parse(info.url),
                        mode: LaunchMode.externalApplication,
                      );
                    } catch (_) {
                      if (context.mounted) {
                        toast(context, 'لنک کھل نہیں سکا');
                      }
                    }
                  },
                  icon: const Icon(Icons.download),
                  label: const Text('ابھی اپڈیٹ کریں',
                      style: TextStyle(fontSize: 20)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ===========================================================================
//  عام چیزیں: سائز، فونٹ، مددگار
// ===========================================================================

const double mm = PdfPageFormat.mm;
const pw.TextDirection rtl = pw.TextDirection.rtl;
const double kPageW = 1000.0;

const String kSizeBroad = 'براڈ شیٹ (380×578 ملی میٹر)';
const String kSizeTab = 'ٹیبلائیڈ (280×430 ملی میٹر)';
const String kSizeCustom = 'حسب ضرورت (اپنا سائز)';

final Map<String, PdfPageFormat> newspaperSizes = {
  'A4': PdfPageFormat.a4,
  'A3': PdfPageFormat.a3,
  kSizeTab: PdfPageFormat(280 * mm, 430 * mm),
  kSizeBroad: PdfPageFormat(380 * mm, 578 * mm),
};

List<String> sizeKeys() => [...newspaperSizes.keys, kSizeCustom];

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

final List<String> kFontNames = [
  'نوٹو نستعلیق اردو',
  'نوٹو نسخ عربی',
  'امیری',
  'لطیف',
  'گلزار نستعلیق',
  'شہرزاد',
  'عارف رقعہ',
  'مرزا',
  'کتیبہ',
  'قاہرہ',
  'طجوّل',
  'المراعی',
  'نوٹو کوفی',
  'نوٹو سینس عربی',
  'ریم کوفی',
  'لالیزار',
  'چینگا',
  'رکّاس',
];

final List<String> kFontFamilies = [
  'Noto Nastaliq Urdu',
  'Noto Naskh Arabic',
  'Amiri',
  'Lateef',
  'Gulzar',
  'Scheherazade New',
  'Aref Ruqaa',
  'Mirza',
  'Katibeh',
  'Cairo',
  'Tajawal',
  'Almarai',
  'Noto Kufi Arabic',
  'Noto Sans Arabic',
  'Reem Kufi',
  'Lalezar',
  'Changa',
  'Rakkas',
];

// نستعلیق فونٹس کو لائنوں میں زیادہ جگہ چاہیے
final Set<int> kTallFonts = {0, 4};
const int kBuiltInFonts = 18;

int gBodyFont = 0;

// ---------------------- اپنے فونٹ شامل کرنا (TTF / OTF) --------------------

Future<Directory> _fontDir() async {
  final base = await getApplicationDocumentsDirectory();
  final d = Directory('${base.path}/fonts');
  if (!await d.exists()) await d.create(recursive: true);
  return d;
}

Future<void> _registerFont(String name, Uint8List bytes) async {
  final n = kFontFamilies.length;
  final fam = 'rg_custom_$n';
  final loader = FontLoader(fam)
    ..addFont(Future.value(ByteData.sublistView(bytes)));
  await loader.load();
  kFontNames.add(name);
  kFontFamilies.add(fam);
  kTallFonts.add(n);
}

Future<void> loadCustomFonts() async {
  final d = await _fontDir();
  final idx = File('${d.path}/index.json');
  if (!await idx.exists()) return;
  final list = jsonDecode(await idx.readAsString()) as List;
  for (final e in list) {
    final m = Map<String, dynamic>.from(e as Map);
    try {
      final bytes = await File('${d.path}/${m['file']}').readAsBytes();
      await _registerFont('${m['name']}', bytes);
    } catch (_) {
      // فائل نہ ملے تو بھی ترتیب برقرار رکھنے کے لیے خالی جگہ نہیں رکھتے
    }
  }
}

/// فائل چن کر نیا فونٹ شامل کرتا ہے۔ کامیابی پر اس کا نمبر، ورنہ -1۔
Future<int> addCustomFont(BuildContext context) async {
  try {
    final r = await FilePicker.platform.pickFiles(
      type: FileType.any,
      withData: true,
    );
    if (r == null || r.files.isEmpty) return -1;
    final f = r.files.first;
    final low = f.name.toLowerCase();
    if (!low.endsWith('.ttf') && !low.endsWith('.otf')) {
      if (context.mounted) {
        toast(context, 'صرف TTF یا OTF فونٹ فائل چنیں');
      }
      return -1;
    }
    final bytes = f.bytes ?? await File(f.path!).readAsBytes();
    final d = await _fontDir();
    final idxFile = File('${d.path}/index.json');
    final list = await idxFile.exists()
        ? (jsonDecode(await idxFile.readAsString()) as List)
        : [];
    final name = f.name.substring(0, f.name.length - 4);
    final fileName = '${DateTime.now().millisecondsSinceEpoch}_${list.length}${low.endsWith('.otf') ? '.otf' : '.ttf'}';
    await File('${d.path}/$fileName').writeAsBytes(bytes);
    list.add({'name': name, 'file': fileName});
    await idxFile.writeAsString(jsonEncode(list));
    await _registerFont(name, bytes);
    if (context.mounted) toast(context, 'فونٹ "$name" شامل ہو گیا');
    return kFontFamilies.length - 1;
  } catch (_) {
    if (context.mounted) toast(context, 'یہ فونٹ شامل نہیں ہو سکا');
    return -1;
  }
}

TextStyle fontStyle(int idx, double size, FontWeight w, Color c, double h) {
  final i = (idx >= 0 && idx < kFontFamilies.length) ? idx : 0;
  if (i >= kBuiltInFonts) {
    return TextStyle(
      fontFamily: kFontFamilies[i],
      fontSize: size,
      fontWeight: w,
      color: c,
      height: h,
    );
  }
  try {
    return GoogleFonts.getFont(
      kFontFamilies[i],
      fontSize: size,
      fontWeight: w,
      color: c,
      height: h,
    );
  } catch (_) {
    return GoogleFonts.notoNastaliqUrdu(
      fontSize: size,
      fontWeight: w,
      color: c,
      height: h,
    );
  }
}

TextStyle nast(double size,
    {bool bold = false,
    Color color = Colors.black,
    double height = 1.9,
    int? font}) {
  final f = font ?? gBodyFont;
  final h = kTallFonts.contains(f) ? height : height * 0.72;
  return fontStyle(
    f,
    size,
    bold ? FontWeight.bold : FontWeight.normal,
    color,
    h,
  );
}

Future<void> ensureFonts(Paper p) async {
  gBodyFont = p.bodyFont;
  final used = <int>{p.bodyFont, p.m.font};
  for (final pg in p.pages) {
    for (final r in pg.rows) {
      for (final b in r.blocks) {
        if (b.headFont >= 0) used.add(b.headFont);
        if (b.bodyFont >= 0) used.add(b.bodyFont);
      }
    }
  }
  for (final f in used) {
    nast(12, font: f);
    nast(12, bold: true, font: f);
  }
  await GoogleFonts.pendingFonts();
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

const List<String> kDays = [
  'پیر',
  'منگل',
  'بدھ',
  'جمعرات',
  'جمعہ',
  'ہفتہ',
  'اتوار',
];

String todayText() {
  final n = DateTime.now();
  return '${n.day}-${n.month}-${n.year}';
}

String todayDay() => kDays[DateTime.now().weekday - 1];

int _idCounter = 0;
String newId() {
  _idCounter++;
  return '${DateTime.now().microsecondsSinceEpoch}$_idCounter';
}

Future<Uint8List?> pickImage({double maxW = 1600}) async {
  final f = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: maxW,
    imageQuality: 88,
  );
  return f?.readAsBytes();
}


Future<Uint8List?> cropPhotoBytes(BuildContext context, Uint8List bytes) async {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) { toast(context, 'تصویر نہیں کھل سکی'); return null; }
  var left = 0.0, top = 0.0, width = 1.0, height = 1.0;
  return showDialog<Uint8List>(context: context, builder: (ctx) => StatefulBuilder(
    builder: (ctx, setS) => AlertDialog(
      title: const Text('تصویر کراپ کریں'),
      content: SizedBox(width: 340, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        AspectRatio(aspectRatio: decoded.width / decoded.height,
          child: Stack(fit: StackFit.expand, children: [
            Image.memory(bytes, fit: BoxFit.contain),
            Align(alignment: Alignment.topLeft, child: FractionallySizedBox(
              widthFactor: width, heightFactor: height, alignment: Alignment.topLeft,
              child: Container(decoration: BoxDecoration(color: Colors.amber.withOpacity(0.12), border: Border.all(color: Colors.amber, width: 3))),
            )),
          ])),
        sliderRow('کراپ چوڑائی', width, 0.15, 1, (v) => setS(() { width = v; left = left.clamp(0.0, 1-width).toDouble(); })),
        sliderRow('کراپ اونچائی', height, 0.15, 1, (v) => setS(() { height = v; top = top.clamp(0.0, 1-height).toDouble(); })),
        sliderRow('بائیں کنارے سے', left, 0, math.max(0.001, 1-width), (v) => setS(() => left = v)),
        sliderRow('اوپر سے', top, 0, math.max(0.001, 1-height), (v) => setS(() => top = v)),
      ]))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('منسوخ')),
        FilledButton.icon(onPressed: () {
          final x = (left * decoded.width).round().clamp(0, decoded.width-1).toInt();
          final y = (top * decoded.height).round().clamp(0, decoded.height-1).toInt();
          final w = (width * decoded.width).round().clamp(1, decoded.width-x).toInt();
          final h = (height * decoded.height).round().clamp(1, decoded.height-y).toInt();
          final out = img.copyCrop(decoded, x: x, y: y, width: w, height: h);
          Navigator.pop(ctx, Uint8List.fromList(img.encodeJpg(out, quality: 92)));
        }, icon: const Icon(Icons.crop), label: const Text('کراپ لاگو کریں')),
      ],
    ),
  ));
}

void toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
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
  TextInputType? type,
  VoidCallback? onTap,
}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextField(
      controller: c,
      maxLines: lines,
      minLines: lines == 1 ? 1 : 2,
      keyboardType: type,
      onTap: onTap,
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
        divisions: math.max(1, (max - min).round()),
        onChanged: onChanged,
      ),
    ],
  );
}

List<Color> gCustomColors = [];

String _hex(Color c) =>
    (c.value & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();

void _rememberColor(Color c) {
  if (kPalette.contains(c) ||
      kBgPalette.contains(c) ||
      gCustomColors.contains(c)) {
    return;
  }
  gCustomColors.insert(0, c);
  if (gCustomColors.length > 14) {
    gCustomColors = gCustomColors.sublist(0, 14);
  }
  saveCustomColors();
}

Future<Color?> pickColor(BuildContext context, Color initial) {
  var c = initial;
  final hex = TextEditingController(text: _hex(initial));
  final swatches = <Color>[
    Colors.black,
    Colors.white,
    Colors.grey.shade800,
    Colors.grey.shade500,
    Colors.grey.shade300,
    for (final m in Colors.primaries) m.shade900,
    for (final m in Colors.primaries) m.shade600,
    for (final m in Colors.primaries) m.shade300,
    for (final m in Colors.primaries) m.shade100,
  ];
  return showDialog<Color>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) {
        final r = (c.value >> 16) & 255;
        final g = (c.value >> 8) & 255;
        final b = c.value & 255;
        void apply(Color n) {
          setS(() {
            c = n;
            hex.text = _hex(n);
          });
        }

        return AlertDialog(
          title: const Text('رنگ چنیں'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    height: 46,
                    decoration: BoxDecoration(
                      color: c,
                      border: Border.all(),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 5,
                    runSpacing: 5,
                    children: [
                      for (final s in swatches)
                        GestureDetector(
                          onTap: () => apply(s),
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: s,
                              border: Border.all(color: Colors.black26),
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  sliderRow('سرخ', r.toDouble(), 0, 255,
                      (v) => apply(Color.fromARGB(255, v.round(), g, b))),
                  sliderRow('سبز', g.toDouble(), 0, 255,
                      (v) => apply(Color.fromARGB(255, r, v.round(), b))),
                  sliderRow('نیلا', b.toDouble(), 0, 255,
                      (v) => apply(Color.fromARGB(255, r, g, v.round()))),
                  TextField(
                    controller: hex,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(
                      labelText: 'ہیکس کوڈ (مثلاً 1B5E20)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (v) {
                      final t = v.replaceAll('#', '').trim();
                      if (t.length == 6) {
                        final n = int.tryParse(t, radix: 16);
                        if (n != null) setS(() => c = Color(0xFF000000 | n));
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('منسوخ'),
            ),
            FilledButton(
              onPressed: () {
                _rememberColor(c);
                Navigator.pop(ctx, c);
              },
              child: const Text('ٹھیک ہے'),
            ),
          ],
        );
      },
    ),
  );
}

Widget colorRow(String label, Color? current, ValueChanged<Color> onPick,
    {List<Color> colors = kPalette, VoidCallback? onAuto}) {
  return Builder(builder: (context) {
    final all = <Color>[...colors, ...gCustomColors];
    Widget dot(Color c) => GestureDetector(
          onTap: () => onPick(c),
          child: Container(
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
        );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(label),
              if (onAuto != null) ...[
                const SizedBox(width: 8),
                TextButton(
                  onPressed: onAuto,
                  child: Text(current == null ? 'خودکار ✓' : 'خودکار'),
                ),
              ],
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (current != null && !all.contains(current)) dot(current),
              for (final c in all) dot(c),
              GestureDetector(
                onTap: () async {
                  final r = await pickColor(context, current ?? Colors.black);
                  if (r != null) onPick(r);
                },
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    border: Border.all(color: Colors.grey),
                  ),
                  child: const Icon(Icons.add, size: 20),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  });
}

Widget fontRow(String label, int current, ValueChanged<int> onPick,
    {bool allowDefault = false}) {
  return Builder(builder: (context) {
    final hasFont = current >= 0 && current < kFontNames.length;
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      subtitle: Text(
        hasFont ? kFontNames[current] : 'عام (اخبار والا فونٹ)',
        style: hasFont
            ? fontStyle(current, 18, FontWeight.normal, Colors.black87, 1.8)
            : null,
      ),
      trailing: const Icon(Icons.font_download),
      onTap: () async {
        final r = await showModalBottomSheet<int>(
          context: context,
          isScrollControlled: true,
          builder: (ctx) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              children: [
                const Padding(
                  padding: EdgeInsets.all(14),
                  child: Text('فونٹ چنیں',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ),
                ListTile(
                  leading: const Icon(Icons.add_circle, color: kGreen),
                  title: const Text('اپنا فونٹ شامل کریں (TTF / OTF فائل)'),
                  onTap: () async {
                    final i = await addCustomFont(ctx);
                    if (i >= 0 && ctx.mounted) Navigator.pop(ctx, i);
                  },
                ),
                if (allowDefault)
                  ListTile(
                    title: const Text('عام (اخبار والا فونٹ)'),
                    selected: current < 0,
                    onTap: () => Navigator.pop(ctx, -1),
                  ),
                for (var i = 0; i < kFontNames.length; i++)
                  ListTile(
                    selected: current == i,
                    title: Text(
                      'اخبار راہگیر کی سرخی',
                      style: fontStyle(
                          i, 22, FontWeight.bold, Colors.black87, 1.9),
                    ),
                    subtitle: Text(kFontNames[i]),
                    trailing: current == i
                        ? const Icon(Icons.check_circle, color: kGreen)
                        : null,
                    onTap: () => Navigator.pop(ctx, i),
                  ),
              ],
            ),
          ),
        );
        if (r != null) onPick(r);
      },
    );
  });
}

Widget chipsRow(String label, List<String> names, int selected,
    ValueChanged<int> onPick) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (var i = 0; i < names.length; i++)
              ChoiceChip(
                label: Text(names[i]),
                selected: i == selected,
                onSelected: (_) => onPick(i),
              ),
          ],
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
//  ماڈل: اخبار -> صفحے -> پٹیاں -> حصے   اور   خبروں کا ذخیرہ
// ===========================================================================

String? _b64(Uint8List? b) => b == null ? null : base64Encode(b);

Uint8List? _unb64(dynamic s) =>
    (s is String && s.isNotEmpty) ? base64Decode(s) : null;

Color _col(dynamic v, Color d) => v is int ? Color(v) : d;

double _dbl(dynamic v, double d) => v is num ? v.toDouble() : d;

int _int(dynamic v, int d) => v is num ? v.toInt() : d;

bool _bool(dynamic v, bool d) => v is bool ? v : d;

String _str(dynamic v, [String d = '']) => v is String ? v : d;

const List<String> kCategories = [
  'قومی خبریں',
  'بین الاقوامی خبریں',
  'سیاسی خبریں',
  'مقامی خبریں',
  'کاروباری خبریں',
  'کھیل',
  'تعلیم',
  'صحت',
  'سماجی خبریں',
  'دیگر خبریں',
];

const List<String> kKinds = ['خبر', 'کالم', 'اداریہ', 'مضمون'];

class Mast {
  Mast({
    this.name = 'روزنامہ راہگیر',
    this.tagline = 'یہاں آیت، حدیث یا نعرہ لکھیں',
    this.day = '',
    this.date = '',
    this.issue = 'جلد 1 شمارہ 1',
    this.price = 'قیمت 20 روپے',
    this.editor = 'چیف ایڈیٹر: ',
    this.city = 'لاہور',
    this.address = '',
    this.phone = '',
    this.color = kGreen,
    this.font = 0,
    this.logo,
    this.nameColor = Colors.white,
    this.height = 150,
    this.logoSize = 110,
    this.logoSide = 0,
    this.hijri = '',
    this.weather = '',
    this.style = 1,
    this.nameSize = 80,
    this.subSize = 18,
    this.emblem = -1,
    this.emblemColor = Colors.white,
    this.banner = '',
    this.verse = '',
  });

  String name, tagline, day, date, issue, price, editor, city, address, phone;
  String hijri, weather, banner, verse;
  Color color, nameColor, emblemColor;
  int font, logoSide, style, emblem;
  double height, logoSize, nameSize, subSize;
  Uint8List? logo;

  Map<String, dynamic> toJson() => {
        'name': name,
        'tagline': tagline,
        'day': day,
        'date': date,
        'issue': issue,
        'price': price,
        'editor': editor,
        'city': city,
        'address': address,
        'phone': phone,
        'color': color.value,
        'font': font,
        'logo': _b64(logo),
        'nameColor': nameColor.value,
        'height': height,
        'logoSize': logoSize,
        'logoSide': logoSide,
        'hijri': hijri,
        'weather': weather,
        'style': style,
        'nameSize': nameSize,
        'subSize': subSize,
        'emblem': emblem,
        'emblemColor': emblemColor.value,
        'banner': banner,
        'verse': verse,
      };

  factory Mast.fromJson(Map<String, dynamic> j) => Mast(
        name: _str(j['name'], 'روزنامہ راہگیر'),
        tagline: _str(j['tagline']),
        day: _str(j['day']),
        date: _str(j['date']),
        issue: _str(j['issue']),
        price: _str(j['price']),
        editor: _str(j['editor']),
        city: _str(j['city']),
        address: _str(j['address']),
        phone: _str(j['phone']),
        color: _col(j['color'], kGreen),
        font: _int(j['font'], 0),
        logo: _unb64(j['logo']),
        nameColor: _col(j['nameColor'], Colors.white),
        height: _dbl(j['height'], 150),
        logoSize: _dbl(j['logoSize'], 110),
        logoSide: _int(j['logoSide'], 0),
        hijri: _str(j['hijri']),
        weather: _str(j['weather']),
        style: _int(j['style'], 0),
        nameSize: _dbl(j['nameSize'], 80),
        subSize: _dbl(j['subSize'], 18),
        emblem: _int(j['emblem'], -1),
        emblemColor: _col(j['emblemColor'], Colors.white),
        banner: _str(j['banner']),
        verse: _str(j['verse']),
      );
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
    this.lineH = 1.9,
    this.letterSp = 0,
    this.tbl = '',
    this.shape = 0,
    this.tag = '',
    this.wordSp = 0,
    this.headBold = true,
    this.bodyBold = false,
    this.headAlign = 0,
    this.bodyAlign = 0,
    this.dark = false,
    this.boxed = false,
    this.photo = false,
    this.fill = false,
    this.color = Colors.black,
    this.bg = Colors.white,
    this.image,
    this.authorImage,
    this.headFont = -1,
    this.bodyFont = -1,
    this.headColor,
    this.textColor,
    this.borderColor = Colors.black,
    this.borderW = 2.5,
    this.wscale = 1.0,
    this.photoFlex = 3,
    this.imageZoom = 1.0,
    this.imageAlignX = 0.0,
    this.imageAlignY = 0.0,
    this.imageRotation = 0,
    this.imageFlipH = false,
    this.imageFlipV = false,
    this.imageFit = 0,
    List<Uint8List>? extra,
  }) : extra = extra ?? [];

  String headline, subhead, body, caption, byline, tbl, tag;
  int span, bodyCols, shape;
  double headSize, bodySize, lineH, letterSp, wordSp;
  bool headBold, bodyBold, dark, boxed, photo, fill;
  int headAlign; // 0 دائیں، 1 درمیان، 2 بائیں
  int bodyAlign; // 0 برابر، 1 دائیں، 2 درمیان، 3 بائیں
  Color color, bg, borderColor;
  Color? headColor, textColor;
  int headFont, bodyFont; // -1 = اخبار کا عام فونٹ
  double borderW, wscale;
  Uint8List? image, authorImage;
  int photoFlex;
  double imageZoom, imageAlignX, imageAlignY;
  int imageRotation, imageFit;
  bool imageFlipH, imageFlipV;
  List<Uint8List> extra;

  int? get hf => headFont >= 0 ? headFont : null;
  int? get bf => bodyFont >= 0 ? bodyFont : null;
  double get weight => math.max(0.1, span * wscale);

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
        lineH: lineH,
        letterSp: letterSp,
        tbl: tbl,
        shape: shape,
        tag: tag,
        wordSp: wordSp,
        headBold: headBold,
        bodyBold: bodyBold,
        headAlign: headAlign,
        bodyAlign: bodyAlign,
        dark: dark,
        boxed: boxed,
        photo: photo,
        fill: fill,
        color: color,
        bg: bg,
        image: image,
        authorImage: authorImage,
        headFont: headFont,
        bodyFont: bodyFont,
        headColor: headColor,
        textColor: textColor,
        borderColor: borderColor,
        borderW: borderW,
        wscale: wscale,
        photoFlex: photoFlex,
        imageZoom: imageZoom, imageAlignX: imageAlignX, imageAlignY: imageAlignY,
        imageRotation: imageRotation, imageFlipH: imageFlipH, imageFlipV: imageFlipV,
        imageFit: imageFit,
        extra: List<Uint8List>.of(extra),
      );

  Map<String, dynamic> toJson() => {
        'headline': headline,
        'subhead': subhead,
        'body': body,
        'caption': caption,
        'byline': byline,
        'span': span,
        'bodyCols': bodyCols,
        'headSize': headSize,
        'bodySize': bodySize,
        'lineH': lineH,
        'letterSp': letterSp,
        'tbl': tbl,
        'shape': shape,
        'tag': tag,
        'wordSp': wordSp,
        'headBold': headBold,
        'bodyBold': bodyBold,
        'headAlign': headAlign,
        'bodyAlign': bodyAlign,
        'dark': dark,
        'boxed': boxed,
        'photo': photo,
        'fill': fill,
        'color': color.value,
        'bg': bg.value,
        'headFont': headFont,
        'bodyFont': bodyFont,
        'headColor': headColor?.value,
        'textColor': textColor?.value,
        'borderColor': borderColor.value,
        'borderW': borderW,
        'wscale': wscale,
        'photoFlex': photoFlex,
        'imageZoom': imageZoom, 'imageAlignX': imageAlignX, 'imageAlignY': imageAlignY,
        'imageRotation': imageRotation, 'imageFlipH': imageFlipH, 'imageFlipV': imageFlipV,
        'imageFit': imageFit,
        'extra': extra.map((e) => base64Encode(e)).toList(),
        'image': _b64(image),
        'authorImage': _b64(authorImage),
      };

  factory Block.fromJson(Map<String, dynamic> j) => Block(
        headline: _str(j['headline']),
        subhead: _str(j['subhead']),
        body: _str(j['body']),
        caption: _str(j['caption']),
        byline: _str(j['byline']),
        span: _int(j['span'], 2),
        bodyCols: _int(j['bodyCols'], 2),
        headSize: _dbl(j['headSize'], 28),
        bodySize: _dbl(j['bodySize'], 13),
        lineH: _dbl(j['lineH'], 1.9),
        letterSp: _dbl(j['letterSp'], 0),
        tbl: _str(j['tbl']),
        shape: _int(j['shape'], 0),
        tag: _str(j['tag']),
        wordSp: _dbl(j['wordSp'], 0),
        headBold: _bool(j['headBold'], true),
        bodyBold: _bool(j['bodyBold'], false),
        headAlign: _int(j['headAlign'], 0),
        bodyAlign: _int(j['bodyAlign'], 0),
        dark: _bool(j['dark'], false),
        boxed: _bool(j['boxed'], false),
        photo: _bool(j['photo'], false),
        fill: _bool(j['fill'], false),
        color: _col(j['color'], Colors.black),
        bg: _col(j['bg'], Colors.white),
        headFont: _int(j['headFont'], -1),
        bodyFont: _int(j['bodyFont'], -1),
        headColor: j['headColor'] is int ? Color(j['headColor'] as int) : null,
        textColor: j['textColor'] is int ? Color(j['textColor'] as int) : null,
        borderColor: _col(j['borderColor'], Colors.black),
        borderW: _dbl(j['borderW'], 2.5),
        wscale: _dbl(j['wscale'], 1.0),
        photoFlex: _int(j['photoFlex'], 3),
        imageZoom: _dbl(j['imageZoom'], 1.0).clamp(1.0, 5.0).toDouble(),
        imageAlignX: _dbl(j['imageAlignX'], 0.0).clamp(-1.0, 1.0).toDouble(),
        imageAlignY: _dbl(j['imageAlignY'], 0.0).clamp(-1.0, 1.0).toDouble(),
        imageRotation: _int(j['imageRotation'], 0) % 4,
        imageFlipH: _bool(j['imageFlipH'], false), imageFlipV: _bool(j['imageFlipV'], false),
        imageFit: _int(j['imageFit'], 0).clamp(0, 2).toInt(),
        extra: ((j['extra'] as List?) ?? [])
            .whereType<String>()
            .where((e) => e.isNotEmpty)
            .map((e) => base64Decode(e))
            .toList(),
        image: _unb64(j['image']),
        authorImage: _unb64(j['authorImage']),
      );
}

class Band {
  Band({this.flex = 3, required this.blocks});

  int flex;
  List<Block> blocks;

  Band copy() =>
      Band(flex: flex, blocks: blocks.map((b) => b.copy()).toList());

  Map<String, dynamic> toJson() => {
        'flex': flex,
        'blocks': blocks.map((b) => b.toJson()).toList(),
      };

  factory Band.fromJson(Map<String, dynamic> j) => Band(
        flex: _int(j['flex'], 3),
        blocks: ((j['blocks'] as List?) ?? [])
            .map((e) => Block.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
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

  Map<String, dynamic> toJson() => {
        'section': section,
        'showMast': showMast,
        'rows': rows.map((r) => r.toJson()).toList(),
      };

  factory NPage.fromJson(Map<String, dynamic> j) => NPage(
        section: _str(j['section']),
        showMast: _bool(j['showMast'], true),
        rows: ((j['rows'] as List?) ?? [])
            .map((e) => Band.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

class NewsItem {
  NewsItem({
    required this.id,
    this.kind = 0,
    this.headline = '',
    this.subhead = '',
    this.city = '',
    this.reporter = '',
    this.date = '',
    this.body = '',
    this.category = 0,
    this.caption = '',
    this.image,
  });

  String id;
  int kind; // 0 خبر، 1 کالم، 2 اداریہ، 3 مضمون
  String headline, subhead, city, reporter, date, body, caption;
  int category;
  Uint8List? image;

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind,
        'headline': headline,
        'subhead': subhead,
        'city': city,
        'reporter': reporter,
        'date': date,
        'body': body,
        'category': category,
        'caption': caption,
        'image': _b64(image),
      };

  factory NewsItem.fromJson(Map<String, dynamic> j) => NewsItem(
        id: _str(j['id'], newId()),
        kind: _int(j['kind'], 0),
        headline: _str(j['headline']),
        subhead: _str(j['subhead']),
        city: _str(j['city']),
        reporter: _str(j['reporter']),
        date: _str(j['date']),
        body: _str(j['body']),
        category: _int(j['category'], 0),
        caption: _str(j['caption']),
        image: _unb64(j['image']),
      );
}

class Paper {
  Paper({
    required this.id,
    this.title = 'میرا اخبار',
    required this.m,
    required this.pages,
    List<NewsItem>? news,
    this.cols = 6,
    this.margin = 14,
    this.gap = 5,
    this.sizeKey = kSizeBroad,
    this.customW = 300,
    this.customH = 450,
    this.landscape = false,
    this.bodyFont = 0,
    this.pageNos = true,
    this.pageNoStyle = 0,
    this.header = '',
    this.footer = '',
    this.watermark = '',
    this.pageBorder = false,
    this.updated = 0,
    this.lineColor = Colors.black,
    this.pageColor = Colors.white,
  }) : news = news ?? [];

  String id, title;
  Mast m;
  List<NPage> pages;
  List<NewsItem> news;
  int cols;
  double margin, gap, customW, customH;
  String sizeKey;
  bool landscape, pageNos, pageBorder;
  int bodyFont, updated, pageNoStyle;
  String header, footer, watermark;
  Color lineColor, pageColor;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'm': m.toJson(),
        'cols': cols,
        'margin': margin,
        'gap': gap,
        'sizeKey': sizeKey,
        'customW': customW,
        'customH': customH,
        'landscape': landscape,
        'bodyFont': bodyFont,
        'pageNos': pageNos,
        'pageNoStyle': pageNoStyle,
        'header': header,
        'footer': footer,
        'watermark': watermark,
        'pageBorder': pageBorder,
        'updated': updated,
        'lineColor': lineColor.value,
        'pageColor': pageColor.value,
        'pages': pages.map((e) => e.toJson()).toList(),
        'news': news.map((e) => e.toJson()).toList(),
      };

  factory Paper.fromJson(Map<String, dynamic> j) {
    final pages = ((j['pages'] as List?) ?? [])
        .map((e) => NPage.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    return Paper(
      id: _str(j['id'], newId()),
      title: _str(j['title'], 'میرا اخبار'),
      m: Mast.fromJson(Map<String, dynamic>.from((j['m'] as Map?) ?? {})),
      pages: pages.isEmpty ? [NPage(rows: [])] : pages,
      news: ((j['news'] as List?) ?? [])
          .map((e) => NewsItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      cols: _int(j['cols'], 6),
      margin: _dbl(j['margin'], 14),
      gap: _dbl(j['gap'], 5),
      sizeKey: _str(j['sizeKey'], kSizeBroad),
      customW: _dbl(j['customW'], 300),
      customH: _dbl(j['customH'], 450),
      landscape: _bool(j['landscape'], false),
      bodyFont: _int(j['bodyFont'], 0),
      pageNos: _bool(j['pageNos'], true),
      pageNoStyle: _int(j['pageNoStyle'], 0),
      header: _str(j['header']),
      footer: _str(j['footer']),
      watermark: _str(j['watermark']),
      pageBorder: _bool(j['pageBorder'], false),
      lineColor: _col(j['lineColor'], Colors.black),
      pageColor: _col(j['pageColor'], Colors.white),
      updated: _int(j['updated'], 0),
    );
  }
}

PdfPageFormat paperFormat(Paper p) {
  PdfPageFormat f;
  if (p.sizeKey == kSizeCustom) {
    f = PdfPageFormat(p.customW * mm, p.customH * mm);
  } else {
    f = newspaperSizes[p.sizeKey] ?? newspaperSizes[kSizeBroad]!;
  }
  return p.landscape ? PdfPageFormat(f.height, f.width) : f;
}

double paperRatio(Paper p) {
  final f = paperFormat(p);
  return f.height / f.width;
}

// ===========================================================================
//  نمونے (6 کالم)، پیمائش، متن کٹنے کی درستی، خودکار ترتیب
// ===========================================================================

const String kFiller =
    'یہاں خبر کا متن لکھیں۔ یہ عبارت صرف نمونے کے طور پر رکھی گئی ہے تاکہ خبر کی جگہ اور کالم نظر آئیں۔ اس پر ٹیپ کر کے اپنی خبر لکھیں، سرخی کا سائز بدلیں اور کالم کم یا زیادہ کریں۔';

String filler(int n) => List.filled(n, kFiller).join(' ');

Block newStory(
  int span, {
  String head = 'خبر کی سرخی یہاں لکھیں',
  double hs = 26,
  int cols = 1,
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
    headAlign: 1,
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
    headAlign: 1,
    bodyAlign: 2,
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

Block newEditorial(int span) {
  return Block(
    headline: 'اداریہ',
    body: filler(4),
    span: span,
    bodyCols: span >= 3 ? 2 : 1,
    headSize: 32,
    dark: true,
    color: Colors.black,
    headAlign: 1,
  );
}

Block newArticle(int span) {
  return Block(
    headline: 'مضمون کا عنوان',
    subhead: 'تعارف: یہاں مضمون کا مختصر تعارف لکھیں',
    byline: 'مصنف کا نام',
    body: filler(4),
    span: span,
    bodyCols: span >= 3 ? 2 : 1,
    headSize: 28,
  );
}

Block newBreaking(int span) {
  return Block(
    headline: 'فوری خبر: یہاں لکھیں',
    span: span,
    dark: true,
    color: const Color(0xFFC62828),
    headAlign: 1,
    headSize: 30,
    bodyCols: 1,
  );
}

Block newWeather(int span) {
  return Block(
    headline: 'آج کا موسم',
    body: 'شہر: صاف موسم، زیادہ سے زیادہ 24 اور کم سے کم 10 ڈگری۔ ہوا: ہلکی۔',
    span: span,
    boxed: true,
    headAlign: 1,
    bodyAlign: 2,
    headSize: 20,
    bodySize: 12,
    bodyCols: 1,
  );
}

Block newPrayer(int span) {
  return Block(
    headline: 'اوقاتِ نماز',
    body: 'فجر 5:30  ظہر 12:15  عصر 3:30  مغرب 5:20  عشاء 6:45',
    span: span,
    boxed: true,
    dark: true,
    color: kGreen,
    headAlign: 1,
    bodyAlign: 2,
    headSize: 20,
    bodySize: 12,
    bodyCols: 1,
  );
}

Block newQuote(int span) {
  return Block(
    headline: '"یہاں اہم اقتباس یا قولِ زریں لکھیں"',
    byline: 'کہنے والے کا نام',
    span: span,
    boxed: true,
    headAlign: 1,
    headSize: 24,
    bodyCols: 1,
  );
}

Block newCartoon(int span) {
  return Block(
    span: span,
    photo: true,
    caption: 'کارٹون',
    headline: 'کارٹون',
    headSize: 18,
    headAlign: 1,
    dark: true,
    color: Colors.black,
    bodyCols: 1,
  );
}

Block newPuzzle(int span) {
  return Block(
    headline: 'آج کی پہیلی',
    body: 'یہاں پہیلی یا معلوماتی سوال لکھیں۔ جواب کل کے شمارے میں۔',
    span: span,
    boxed: true,
    headAlign: 1,
    headSize: 20,
    bodySize: 12,
    bodyCols: 1,
  );
}

Block newNotice(int span) {
  return Block(
    headline: 'اعلان / ضروری اطلاع',
    body: 'یہاں اعلان کا متن لکھیں۔',
    span: span,
    boxed: true,
    dark: true,
    color: const Color(0xFFEF6C00),
    headAlign: 1,
    headSize: 20,
    bodySize: 13,
    bodyCols: 1,
  );
}

Block newTable(int span) {
  return Block(
    headline: 'جدول کا عنوان',
    tbl: 'نام | وقت | جگہ\nپہلا | 9:00 | لاہور\nدوسرا | 10:00 | کراچی\nتیسرا | 11:00 | ملتان',
    span: span,
    boxed: true,
    dark: true,
    color: const Color(0xFF1B5E20),
    headAlign: 1,
    headSize: 20,
    bodySize: 13,
    bodyCols: 1,
    borderW: 1,
  );
}

/// k: 1 چوکور، 2 دائرہ، 3 لکیر، 4 تیر
Block newShape(int span, int k) {
  return Block(
    span: span,
    shape: k,
    dark: k <= 2,
    color: const Color(0xFF1565C0),
    borderColor: Colors.black,
    borderW: 3,
    bodyCols: 1,
  );
}

const List<String> kTemplateNames = [
  'پہلا صفحہ',
  'اندرونی خبروں کا صفحہ',
  'کالم / ادارتی صفحہ',
  'پورے صفحے کا اشتہار',
  'خالی صفحہ',
  'میگزین: سرورق',
  'میگزین: فہرست',
  'میگزین: خاص تحریر',
  'ایک بڑی خبر (جلی سرخی)',
  'تصویری صفحہ',
  'کھیل کا صفحہ',
  'کالم نگاروں کا صفحہ',
  'خبرنامہ (مختصر خبریں)',
  'چھوٹے اشتہارات کا صفحہ',
  'خواتین و بچوں کا صفحہ',
];

const List<String> kSectionNames = [
  'مقامی خبریں',
  'قومی خبریں',
  'بین الاقوامی خبریں',
  'کاروبار اور معیشت',
  'کھیل',
  'کالم اور اداریہ',
  'اشتہارات اور متفرق خبریں',
];

NPage makePage(int t, Color accent, {String? section}) {
  switch (t) {
    case 0:
      return NPage(rows: [
        Band(flex: 4, blocks: [
          newStory(4,
              head: 'سب سے اہم خبر کی بڑی سرخی',
              hs: 46,
              cols: 3,
              photo: true,
              n: 4),
          newStory(2, head: 'دوسری اہم خبر', hs: 26, cols: 1, n: 4),
        ]),
        Band(flex: 3, blocks: [
          newStory(2, head: 'تیسری خبر', hs: 22, photo: true),
          newStory(2, head: 'چوتھی خبر', hs: 22),
          newStory(2, head: 'پانچویں خبر', hs: 22, photo: true),
        ]),
        Band(flex: 3, blocks: [
          newPhoto(2),
          newStory(4,
              head: 'نمایاں خبر کی سرخی', hs: 34, cols: 3, dark: true),
        ]),
        Band(flex: 2, blocks: [
          newAd(2),
          newStory(2, head: 'چھٹی خبر', hs: 22, n: 2),
          newStory(2, head: 'ساتویں خبر', hs: 22, n: 2),
        ]),
      ]);
    case 1:
      final name1 = section ?? 'ملکی خبریں';
      return NPage(section: name1, rows: [
        Band(flex: 1, blocks: [newSection(6, name1, accent)]),
        Band(flex: 3, blocks: [
          newStory(3, head: 'پہلی خبر کی سرخی', hs: 30, cols: 2, photo: true),
          newStory(3, head: 'دوسری خبر کی سرخی', hs: 30, cols: 2),
        ]),
        Band(flex: 3, blocks: [
          newStory(2, head: 'تیسری خبر', hs: 22),
          newStory(2, head: 'چوتھی خبر', hs: 22, photo: true),
          newStory(2, head: 'پانچویں خبر', hs: 22),
        ]),
        Band(flex: 3, blocks: [
          newStory(4, head: 'نمایاں خبر کی سرخی', hs: 34, cols: 3, dark: true),
          newAd(2),
        ]),
      ]);
    case 2:
      final name2 = section ?? 'ادارتی صفحہ';
      return NPage(section: name2, rows: [
        Band(flex: 1, blocks: [newSection(6, name2, accent)]),
        Band(flex: 3, blocks: [newEditorial(4), newAuthor(2)]),
        Band(flex: 1, blocks: [newSection(6, 'مزید کالم', accent)]),
        Band(flex: 4, blocks: [newAuthor(2), newAuthor(2), newAuthor(2)]),
      ]);
    case 3:
      return NPage(section: section ?? 'اشتہار', showMast: false, rows: [
        Band(flex: 10, blocks: [newFull(6)]),
      ]);
    case 5:
      return NPage(rows: [
        Band(flex: 9, blocks: [newFull(6)]),
        Band(flex: 3, blocks: [
          Block(
            headline: 'سرورق کہانی: یہاں عنوان لکھیں',
            subhead: 'مختصر تعارف یہاں لکھیں',
            span: 6,
            dark: true,
            color: accent,
            headAlign: 1,
            headSize: 34,
            bodyCols: 1,
          ),
        ]),
      ]);
    case 6:
      return NPage(section: 'فہرست', showMast: false, rows: [
        Band(flex: 1, blocks: [newSection(6, 'فہرست مضامین', accent)]),
        Band(flex: 9, blocks: [
          Block(
            body:
                'خاص تحریر ۔ صفحہ 4    انٹرویو ۔ صفحہ 8    افسانہ ۔ صفحہ 12    کھیل ۔ صفحہ 16    صحت ۔ صفحہ 20    خواتین ۔ صفحہ 24    بچوں کا صفحہ ۔ صفحہ 28',
            span: 6,
            bodyCols: 2,
            bodySize: 18,
            lineH: 2.4,
          ),
        ]),
      ]);
    case 7:
      return NPage(section: 'خاص تحریر', showMast: false, rows: [
        Band(flex: 5, blocks: [
          newStory(6, head: 'تحریر کا عنوان', hs: 38, photo: true, cols: 2, n: 3),
        ]),
        Band(flex: 5, blocks: [
          newStory(6, head: 'ذیلی عنوان', hs: 24, cols: 3, n: 6),
        ]),
      ]);
    case 8:
      return NPage(rows: [
        Band(flex: 6, blocks: [
          newStory(6, head: 'سب سے بڑی خبر کی جلی سرخی', hs: 64, photo: true, cols: 3, n: 5),
        ]),
        Band(flex: 4, blocks: [
          newStory(2, hs: 24, n: 3),
          newStory(2, hs: 24, n: 3),
          newStory(2, hs: 24, n: 3),
        ]),
      ]);
    case 9:
      return NPage(rows: [
        Band(flex: 8, blocks: [newFull(6)]),
        Band(flex: 2, blocks: [
          newStory(6, head: 'تصویر کی کہانی', hs: 30, cols: 3, n: 2),
        ]),
      ]);
    case 10:
      return NPage(section: 'کھیل', showMast: false, rows: [
        Band(flex: 1, blocks: [newSection(6, 'کھیل', accent)]),
        Band(flex: 5, blocks: [
          newStory(4, head: 'کھیل کی نمایاں خبر', hs: 36, photo: true, cols: 2, n: 4),
          newStory(2, hs: 22, n: 4),
        ]),
        Band(flex: 4, blocks: [
          newStory(2, hs: 20, photo: true, n: 2),
          newStory(2, hs: 20, photo: true, n: 2),
          newStory(2, hs: 20, photo: true, n: 2),
        ]),
      ]);
    case 11:
      return NPage(section: 'کالم', showMast: false, rows: [
        Band(flex: 1, blocks: [newSection(6, 'کالم', accent)]),
        Band(flex: 5, blocks: [newAuthor(2), newAuthor(2), newAuthor(2)]),
        Band(flex: 5, blocks: [newAuthor(2), newAuthor(2), newAuthor(2)]),
      ]);
    case 12:
      return NPage(section: 'خبرنامہ', showMast: false, rows: [
        Band(flex: 1, blocks: [newSection(6, 'خبرنامہ', accent)]),
        for (var r = 0; r < 3; r++)
          Band(flex: 3, blocks: [
            newStory(2, hs: 18, n: 2),
            newStory(2, hs: 18, n: 2),
            newStory(2, hs: 18, n: 2),
          ]),
      ]);
    case 13:
      return NPage(section: 'اشتہارات', showMast: false, rows: [
        Band(flex: 1, blocks: [newSection(6, 'اشتہارات', accent)]),
        for (var r = 0; r < 3; r++)
          Band(flex: 3, blocks: [newAd(2), newAd(2), newAd(2)]),
      ]);
    case 14:
      return NPage(section: 'خواتین و بچے', showMast: false, rows: [
        Band(flex: 1, blocks: [newSection(6, 'خواتین و بچے', accent)]),
        Band(flex: 5, blocks: [
          newStory(3, head: 'گھر داری کی بات', hs: 28, photo: true, cols: 1, n: 3),
          newStory(3, head: 'بچوں کا کونا', hs: 28, photo: true, cols: 1, n: 3),
        ]),
        Band(flex: 4, blocks: [newPuzzle(2), newQuote(2), newWeather(2)]),
      ]);
    default:
      return NPage(rows: [
        Band(flex: 3, blocks: [
          newStory(6, head: 'سرخی یہاں لکھیں', hs: 40, cols: 3),
        ]),
      ]);
  }
}

List<NPage> makeSampleIssue(Color accent) {
  return [
    makePage(0, accent),
    makePage(1, accent, section: 'مقامی خبریں'),
    makePage(1, accent, section: 'قومی خبریں'),
    makePage(1, accent, section: 'بین الاقوامی خبریں'),
    makePage(1, accent, section: 'کاروبار اور معیشت'),
    makePage(1, accent, section: 'کھیل'),
    makePage(2, accent, section: 'کالم اور اداریہ'),
    makePage(1, accent, section: 'اشتہارات اور متفرق خبریں'),
  ];
}

Paper makePaper(String title, Mast? mastTemplate) {
  final m = mastTemplate ?? Mast();
  m.date = todayText();
  m.day = todayDay();
  return Paper(
    id: newId(),
    title: title,
    m: m,
    pages: [makePage(0, m.color)],
  );
}

/// کالموں کی تعداد بدلنے پر ہر پٹی کی چوڑائیاں نئے سرے سے بانٹنا
void rescaleCols(Paper p, int newCols) {
  final old = p.cols;
  if (old == newCols) return;
  for (final pg in p.pages) {
    for (final band in pg.rows) {
      final bl = band.blocks;
      if (bl.isEmpty) continue;
      for (final b in bl) {
        b.wscale = 1;
      }
      if (bl.length >= newCols) {
        for (final b in bl) {
          b.span = 1;
        }
        continue;
      }
      var sum = 0;
      for (final b in bl) {
        b.span = math.max(1, (b.span * newCols / old).round());
        sum += b.span;
      }
      var i = bl.length - 1;
      var guard = 0;
      while (sum != newCols && guard < 60) {
        if (sum < newCols) {
          bl[i].span++;
          sum++;
        } else if (bl[i].span > 1) {
          bl[i].span--;
          sum--;
        }
        i = (i - 1 + bl.length) % bl.length;
        guard++;
      }
    }
  }
  p.cols = newCols;
}

// ---------------------------- پیمائش --------------------------------------

double _textH(String s, TextStyle st, double w, TextAlign al) {
  if (s.isEmpty) return 0;
  final tp = TextPainter(
    text: TextSpan(text: s, style: st),
    textDirection: TextDirection.rtl,
    textAlign: al,
  )..layout(maxWidth: math.max(20, w));
  return tp.height;
}

double blockNeed(Block b, double w, double gap) {
  if (b.fill) return 200;
  var iw = w - 2 * gap - 2;
  if (b.boxed) iw -= 13;
  var h = 10.0;
  if (b.headline.isNotEmpty) {
    h += _textH(
      b.headline,
      nast(b.headSize, bold: b.headBold, height: 1.5, font: b.hf),
      iw - 8,
      TextAlign.right,
    );
  }
  if (b.subhead.isNotEmpty) {
    h += _textH(
      b.subhead,
      nast(b.bodySize + 3, bold: true, height: 1.7, font: b.bf),
      iw - 8,
      TextAlign.right,
    );
  }
  if (b.byline.isNotEmpty || b.authorImage != null) {
    h += b.authorImage != null
        ? 66
        : math.max(
            30,
            _textH(
                  b.byline,
                  nast(15, bold: true, height: 1.6, font: b.bf),
                  iw - 16,
                  TextAlign.right,
                ) +
                6,
          );
  }
  var bodyH = 0.0;
  if (b.body.isNotEmpty) {
    final n = b.bodyCols < 1 ? 1 : b.bodyCols;
    final parts = splitWords(b.body, n);
    final cw = iw / n - 8;
    for (final part in parts) {
      bodyH = math.max(
        bodyH,
        _textH(
          part,
          nast(b.bodySize, bold: b.bodyBold, height: b.lineH, font: b.bf)
              .copyWith(letterSpacing: b.letterSp, wordSpacing: b.wordSp),
          cw,
          TextAlign.justify,
        ),
      );
    }
  }
  if (b.photo) {
    final photoMin = iw * 0.55 + (b.caption.isNotEmpty ? 26 : 0);
    if (b.body.isNotEmpty) {
      final pf = b.photoFlex < 1 ? 1 : b.photoFlex;
      h += math.max(bodyH * (pf + 4) / 4, photoMin * (pf + 4) / pf);
    } else {
      h += photoMin;
    }
  } else {
    h += bodyH;
  }
  if (b.boxed) h += 13;
  return h;
}

double bandNeed(Band band, double innerW, double gap) {
  var sum = 0.0;
  for (final b in band.blocks) {
    sum += b.weight;
  }
  var need = 0.0;
  for (final b in band.blocks) {
    final w = innerW * b.weight / sum;
    need = math.max(need, blockNeed(b, w, gap));
  }
  return need + 2;
}

double contentH(Paper p, bool mast) {
  final h = kPageW * paperRatio(p) - 2 * p.margin;
  final head = mast ? p.m.height + (p.m.tagline.isNotEmpty ? 30 : 0) + 8 : 46;
  final foot = p.pageNos ? 24 : 0;
  return h - head - 4 - foot;
}

/// وہ حصے جن کا متن اس وقت کٹ رہا ہے
List<String> overflowReport(Paper p) {
  final out = <String>[];
  final innerW = kPageW - 2 * p.margin;
  for (var i = 0; i < p.pages.length; i++) {
    final pg = p.pages[i];
    if (pg.rows.isEmpty) continue;
    final avail = contentH(p, pg.showMast);
    var sumFlex = 0;
    for (final r in pg.rows) {
      sumFlex += math.max(1, r.flex);
    }
    for (final band in pg.rows) {
      final actual = avail * math.max(1, band.flex) / sumFlex;
      var sumW = 0.0;
      for (final b in band.blocks) {
        sumW += b.weight;
      }
      for (final b in band.blocks) {
        final w = innerW * b.weight / sumW;
        if (blockNeed(b, w, p.gap) > actual + 3) {
          final t = b.headline.isEmpty ? 'بغیر سرخی' : b.headline;
          out.add('صفحہ ${i + 1}: "$t" کا مواد کٹ رہا ہے');
        }
      }
    }
  }
  return out;
}

/// پٹیوں کی اونچائی ناپ کر صفحہ بھر دینا؛ جگہ کم ہو تو متن کا سائز تھوڑا گھٹانا
void fixOverflow(Paper p) {
  final innerW = kPageW - 2 * p.margin;
  for (final pg in p.pages) {
    if (pg.rows.isEmpty) continue;
    final avail = contentH(p, pg.showMast);
    for (var iter = 0; iter < 60; iter++) {
      final needs = pg.rows
          .map((r) => bandNeed(r, innerW, p.gap) * 1.05)
          .toList();
      final sum = needs.fold<double>(0, (a, b) => a + b);
      if (sum <= avail) {
        for (var i = 0; i < pg.rows.length; i++) {
          pg.rows[i].flex = math.max(1, (needs[i] / sum * 100).round());
        }
        break;
      }
      var idx = 0;
      for (var i = 1; i < needs.length; i++) {
        if (needs[i] > needs[idx]) idx = i;
      }
      var changed = false;
      for (final b in pg.rows[idx].blocks) {
        if (b.bodySize > 9) {
          b.bodySize -= 0.5;
          changed = true;
        } else if (b.headSize > 14) {
          b.headSize -= 1;
          changed = true;
        }
      }
      if (!changed) {
        for (var i = 0; i < pg.rows.length; i++) {
          pg.rows[i].flex = math.max(1, (needs[i] / sum * 100).round());
        }
        break;
      }
    }
  }
}

// ---------------------------- خبر سے حصہ ----------------------------------

Block blockFromNews(NewsItem n, int span, int cols, {double hs = 24}) {
  final bc = (span / 2).round().clamp(1, 4).toInt();
  final b = Block(
    headline: n.headline,
    subhead: n.subhead,
    body: n.body,
    span: span,
    bodyCols: bc,
    headSize: hs,
    caption: n.caption,
  );
  if (n.kind == 1) {
    b.byline = n.reporter;
    b.authorImage = n.image;
  } else {
    b.photo = n.image != null;
    b.image = n.image;
    final parts = <String>[];
    if (n.city.isNotEmpty) parts.add(n.city);
    if (n.reporter.isNotEmpty) parts.add(n.reporter);
    b.byline = parts.join(' — ');
    if (b.photo && b.caption.isEmpty) b.caption = ' ';
  }
  if (n.kind == 2) {
    b.dark = true;
    b.headAlign = 1;
  }
  return b;
}

List<List<Block>> bandBlocks(List<NewsItem> its, int cols) {
  final res = <List<Block>>[];
  if (cols < 3) {
    for (final n in its) {
      res.add([blockFromNews(n, cols, cols, hs: 30)]);
    }
    return res;
  }
  final lead = math.max(2, (cols * 2 / 3).round());
  var i = 0;
  var first = true;
  while (i < its.length) {
    final left = its.length - i;
    if (first && left >= 2) {
      res.add([
        blockFromNews(its[i], lead, cols, hs: 38),
        blockFromNews(its[i + 1], cols - lead, cols, hs: 24),
      ]);
      i += 2;
    } else if (left >= 3) {
      final s = cols ~/ 3;
      res.add([
        blockFromNews(its[i], s, cols),
        blockFromNews(its[i + 1], s, cols),
        blockFromNews(its[i + 2], cols - 2 * s, cols),
      ]);
      i += 3;
    } else if (left == 2) {
      final s = cols ~/ 2;
      res.add([
        blockFromNews(its[i], s, cols, hs: 28),
        blockFromNews(its[i + 1], cols - s, cols, hs: 28),
      ]);
      i += 2;
    } else {
      res.add([blockFromNews(its[i], cols, cols, hs: 34)]);
      i++;
    }
    first = false;
  }
  return res;
}

/// خبروں کو ناپ کر صفحات پر ترتیب دیتا ہے؛ متن کٹنے نہیں دیتا
Future<List<NPage>> autoPages(
  Paper p,
  List<NewsItem> items, {
  required bool group,
  required bool bottomAd,
}) async {
  await ensureFonts(p);
  final cols = p.cols;
  final innerW = kPageW - 2 * p.margin;
  final availAll = contentH(p, false);
  final adNeed = bottomAd ? 96.0 : 0.0;
  final room = availAll - adNeed;

  final groups = <MapEntry<String, List<NewsItem>>>[];
  if (group) {
    for (var c = 0; c < kCategories.length; c++) {
      final l = items.where((e) => e.category == c).toList();
      if (l.isNotEmpty) groups.add(MapEntry(kCategories[c], l));
    }
  } else if (items.isNotEmpty) {
    groups.add(MapEntry('', items));
  }

  final pages = <NPage>[];
  for (final g in groups) {
    var rows = <Band>[];
    var needs = <double>[];
    var used = 0.0;
    var added = 0;

    void flush() {
      if (rows.isEmpty) return;
      final r = List<Band>.from(rows);
      final n = List<double>.from(needs);
      if (bottomAd) {
        r.add(Band(flex: 1, blocks: [newAd(cols)]));
        n.add(adNeed);
      }
      final sum = n.fold<double>(0, (a, b) => a + b);
      for (var i = 0; i < r.length; i++) {
        r[i].flex = math.max(1, (n[i] / sum * 100).round());
      }
      pages.add(NPage(section: g.key, showMast: false, rows: r));
      rows = <Band>[];
      needs = <double>[];
      used = 0;
      added = 0;
    }

    void startPage(bool bar) {
      if (bar && g.key.isNotEmpty) {
        rows.add(Band(flex: 1, blocks: [newSection(cols, g.key, p.m.color)]));
        needs.add(64);
        used = 64;
      }
    }

    startPage(true);
    for (final blocks in bandBlocks(g.value, cols)) {
      final band = Band(flex: 1, blocks: blocks);
      var need = bandNeed(band, innerW, p.gap) * 1.06;
      var guard = 0;
      while (need > room && guard < 40) {
        var changed = false;
        for (final b in blocks) {
          if (b.bodySize > 9) {
            b.bodySize -= 0.5;
            changed = true;
          }
        }
        if (!changed) break;
        need = bandNeed(band, innerW, p.gap) * 1.06;
        guard++;
      }
      if (added > 0 && used + need > room) {
        flush();
        startPage(false);
      }
      rows.add(band);
      needs.add(need);
      used += need;
      added++;
    }
    flush();
  }
  return pages;
}


/// کسی حصے کی جگہ (صفحے کے نقطوں میں)؛ لکھتے وقت ذرا بڑا دکھانے کے کام آتی ہے
Rect blockRect(Paper p, NPage pg, int bi, int ki) {
  final innerW = kPageW - 2 * p.margin;
  final head =
      pg.showMast ? p.m.height + (p.m.tagline.isNotEmpty ? 30 : 0) + 8 : 46.0;
  final avail = contentH(p, pg.showMast);
  var sumFlex = 0;
  for (final r in pg.rows) {
    sumFlex += math.max(1, r.flex);
  }
  var before = 0;
  for (var i = 0; i < bi; i++) {
    before += math.max(1, pg.rows[i].flex);
  }
  final top = p.margin + head + 4 + avail * before / sumFlex;
  final h = avail * math.max(1, pg.rows[bi].flex) / sumFlex;
  final band = pg.rows[bi];
  var sumW = 0.0;
  for (final b in band.blocks) {
    sumW += b.weight;
  }
  var wBefore = 0.0;
  for (var j = 0; j < ki; j++) {
    wBefore += band.blocks[j].weight;
  }
  final w = innerW * band.blocks[ki].weight / sumW;
  final right = kPageW - p.margin - innerW * wBefore / sumW;
  return Rect.fromLTWH(right - w, top, w, h);
}

/// کسی پٹی کے حصوں کی چوڑائیاں دوبارہ کل کالموں کے برابر کرنا
void normalizeBand(Band band, int cols) {
  final bl = band.blocks;
  if (bl.isEmpty) return;
  for (final b in bl) {
    b.wscale = 1;
  }
  if (bl.length >= cols) {
    for (final b in bl) {
      b.span = 1;
    }
    return;
  }
  var total = 0;
  for (final b in bl) {
    total += b.span;
  }
  var sum = 0;
  for (final b in bl) {
    b.span = math.max(1, (b.span * cols / total).round());
    sum += b.span;
  }
  var i = bl.length - 1;
  var guard = 0;
  while (sum != cols && guard < 60) {
    if (sum < cols) {
      bl[i].span++;
      sum++;
    } else if (bl[i].span > 1) {
      bl[i].span--;
      sum--;
    }
    i = (i - 1 + bl.length) % bl.length;
    guard++;
  }
}


// ===========================================================================
//  اخبار اور میگزین کے ڈیزائن
// ===========================================================================

class PaperDesign {
  const PaperDesign(this.name, this.color, this.nameColor, this.font,
      this.style, this.emblem, this.line, this.page,
      {this.mag = false});
  final String name;
  final Color color, nameColor, line, page;
  final int font, style, emblem;
  final bool mag;
}

const Color _white = Color(0xFFFFFFFF);
const Color _black = Color(0xFF000000);

const List<PaperDesign> kDesigns = [
  PaperDesign('کلاسک سبز', Color(0xFF1B5E20), _white, 0, 1, -1, _black, _white),
  PaperDesign('شاہی نیلا', Color(0xFF0D47A1), _white, 4, 3, 0, Color(0xFF0D47A1), _white),
  PaperDesign('سرخ روزنامہ', Color(0xFFB71C1C), _white, 0, 2, -1, _black, _white),
  PaperDesign('سیاہ و سفید', _black, _white, 2, 2, -1, _black, Color(0xFFFAFAFA)),
  PaperDesign('پرانا سنہری', Color(0xFF6D4C41), _white, 5, 1, 2, Color(0xFF4E342E), Color(0xFFFFF3D6)),
  PaperDesign('سمندری فیروزی', Color(0xFF006064), _white, 9, 3, 3, Color(0xFF006064), _white),
  PaperDesign('جامنی شام', Color(0xFF4A148C), _white, 6, 1, 1, Color(0xFF4A148C), Color(0xFFF6EEF9)),
  PaperDesign('نارنجی تازہ', Color(0xFFE65100), _white, 10, 3, 8, _black, _white),
  PaperDesign('سرمئی سادہ', Color(0xFF37474F), _white, 1, 2, -1, Color(0xFF37474F), Color(0xFFECEFF1)),
  PaperDesign('گلابی خواتین', Color(0xFFAD1457), _white, 7, 1, 4, Color(0xFFAD1457), Color(0xFFFDEEF4)),
  PaperDesign('سبز و کریم', Color(0xFF004D40), _white, 4, 3, 5, Color(0xFF004D40), Color(0xFFFFFBE6)),
  PaperDesign('گہرا سرمئی', Color(0xFF212121), _white, 0, 1, 6, _black, _white),
  PaperDesign('جدید سیاہ سنہری', Color(0xFF111111), Color(0xFFFFD54F), 0, 3, 0, Color(0xFF111111), _white),
  PaperDesign('جدید نیلا سرخ', Color(0xFF1A237E), _white, 9, 1, 7, Color(0xFFB71C1C), _white),
  PaperDesign('زمرد', Color(0xFF00695C), _white, 4, 2, 11, Color(0xFF00695C), Color(0xFFF1FAF8)),
  PaperDesign('عنابی', Color(0xFF880E4F), _white, 6, 3, 1, Color(0xFF880E4F), Color(0xFFFFF5F8)),
  PaperDesign('ریگستانی', Color(0xFFBF360C), _white, 5, 1, 5, Color(0xFF5D4037), Color(0xFFFFF4E0)),
  PaperDesign('برفیلا نیلا', Color(0xFF0277BD), _white, 10, 2, 3, Color(0xFF0277BD), Color(0xFFEAF6FD)),
  PaperDesign('میگزین جامنی', Color(0xFF6A1B9A), _white, 8, 3, 4, Color(0xFF6A1B9A), Color(0xFFF8F0FB), mag: true),
  PaperDesign('میگزین سنہرا', Color(0xFFF9A825), Color(0xFF212121), 9, 3, 0, Color(0xFFF9A825), Color(0xFFFFFBEA), mag: true),
  PaperDesign('میگزین گلاب', Color(0xFFC2185B), _white, 8, 3, 4, Color(0xFFC2185B), _white, mag: true),
  PaperDesign('میگزین نیلگوں', Color(0xFF0277BD), _white, 9, 1, 3, Color(0xFF0277BD), Color(0xFFF1F8FD), mag: true),
  PaperDesign('ڈائجسٹ بھورا', Color(0xFF5D4037), _white, 5, 2, 2, Color(0xFF5D4037), Color(0xFFFFF8E7), mag: true),
];

const List<IconData> kEmblems = [
  Icons.star,
  Icons.nightlight_round,
  Icons.menu_book,
  Icons.public,
  Icons.edit,
  Icons.mosque,
  Icons.account_balance,
  Icons.flag,
  Icons.bolt,
  Icons.local_fire_department,
  Icons.shield,
  Icons.visibility,
];

const List<String> kEmblemNames = [
  'ستارہ',
  'ہلال',
  'کتاب',
  'دنیا',
  'قلم',
  'مسجد',
  'عمارت',
  'جھنڈا',
  'بجلی',
  'شعلہ',
  'ڈھال',
  'آنکھ',
];

void applyDesign(Paper p, PaperDesign d) {
  final m = p.m;
  m.color = d.color;
  m.nameColor = d.nameColor;
  m.font = d.font;
  m.style = d.style;
  m.emblem = d.emblem;
  m.emblemColor = d.style == 2 ? d.color : d.nameColor;
  p.lineColor = d.line;
  p.pageColor = d.page;
  for (final pg in p.pages) {
    for (final band in pg.rows) {
      for (final b in band.blocks) {
        if (b.dark && b.color.value != 0xFF000000) b.color = d.color;
      }
    }
  }
}

void makeMagazine(Paper p) {
  p.pages = [
    makePage(5, p.m.color),
    makePage(6, p.m.color),
    makePage(7, p.m.color),
    makePage(7, p.m.color),
  ];
  p.m.name = 'ماہنامہ راہگیر';
  p.m.height = 130;
  p.m.tagline = '';
  p.m.issue = 'شمارہ 1';
  p.m.price = 'قیمت 100 روپے';
  p.sizeKey = 'A4';
}

/// ایک ہی خبر کا الگ صفحہ (ماسٹ ہیڈ + خبر) بنانے کے لیے
Paper singleNewsPaper(Paper src, Block blk) {
  final b = blk.copy();
  b.span = src.cols;
  b.wscale = 1;
  final innerW = kPageW - 2 * src.margin;
  var need = b.fill ? 700.0 : blockNeed(b, innerW, src.gap) + 20;
  if (need < 200) need = 200;
  final head =
      src.m.height + (src.m.tagline.isNotEmpty ? 30 : 0) + 8;
  final pageH = 2 * src.margin + head + 4 + need;
  return Paper(
    id: 'single',
    title: 'khabar',
    m: src.m,
    pages: [
      NPage(rows: [Band(flex: 1, blocks: [b])]),
    ],
    cols: src.cols,
    margin: src.margin,
    gap: src.gap,
    sizeKey: kSizeCustom,
    customW: 100,
    customH: 100 * pageH / kPageW,
    pageNos: false,
    bodyFont: src.bodyFont,
    lineColor: src.lineColor,
    pageColor: src.pageColor,
  );
}


// ===========================================================================
//  تین مکمل اشاعتی نمونے (کلاسیکل، جدید پروفیشنل، اداریاتی و تحقیقی)
// ===========================================================================

final List<String> kEditionNames = [
  'کلاسیکل اردو روزنامہ (8 صفحات)',
  'جدید پروفیشنل اخبار (10 صفحات)',
  'اداریاتی و تحقیقی اخبار (8 صفحات)',
  'روزنامہ طرز 1: سبز نام، سیاہ پٹیاں (8 صفحات)',
  'روزنامہ طرز 2: سبز نام، نیلی پٹیاں (8 صفحات)',
  'روزنامہ طرز 3: سیاہ و سفید (8 صفحات)',
  'روزنامہ طرز 4: سبز نام، گہری نیلی پٹیاں (8 صفحات)',
  'روزنامہ طرز 5: مکمل اخباری پہلا صفحہ (جلی سرخی، تصویری پٹیاں) (8 صفحات)',
  'روزنامہ طرز 6: اشتہار اور اہم خبروں والا پہلا صفحہ (8 صفحات)',
  'روزنامہ طرز 7: سرخ پٹی اور تصویری خبروں والا پہلا صفحہ (8 صفحات)',
  'روزنامہ طرز 8: چھوٹی تصاویر اور بڑی جلی سرخی والا پہلا صفحہ (8 صفحات)',
  ..._extraEditionNames,
  'VIP لاہور بروڈشیٹ — کلاسیکل اردو روزنامہ (8 صفحات)',
  'گھنا قومی روزنامہ: بہت بڑی جلی سرخی اور بائیں تصویری کالم (8 صفحات)',
  ..._moreEditionNames,
];

const List<String> _palNames = ['نیلا', 'سرخ', 'سبز', 'نارنجی', 'جامنی'];
const List<String> _layNames = ['اشتہاری', 'قومی', 'تصویری', 'جلی سرخی'];
const List<Color> _palColors = [
  Color(0xFF0D47A1),
  Color(0xFFC62828),
  Color(0xFF1B5E20),
  Color(0xFFE65100),
  Color(0xFF4A148C),
];
final List<String> _extraEditionNames = [
  for (var j = 0; j < 20; j++)
    'نیا ٹیمپلیٹ ${j + 1}: ${_layNames[j % 4]} اخبار — ${_palNames[j ~/ 4]} (8 صفحات)',
];

const List<String> _morePalNames = ['فیروزی', 'سنہری', 'مرجانی', 'سرمئی', 'نیلا سبز'];
const List<Color> _morePalColors = [
  Color(0xFF006064),
  Color(0xFF8D6E00),
  Color(0xFFAD1457),
  Color(0xFF455A64),
  Color(0xFF00695C),
];
final List<String> _moreEditionNames = [
  for (var j = 0; j < 20; j++)
    'خصوصی ٹیمپلیٹ ${j + 1}: ${_layNames[j % 4]} اخبار — ${_morePalNames[j ~/ 4]} (8 صفحات)',
];

Block _author(int span, String head, Color c) {
  final b = newAuthor(span);
  b.headline = head;
  b.color = c;
  return b;
}

Block _research(int span, Color accent) {
  return Block(
    headline: 'تحقیقی رپورٹ: عنوان یہاں لکھیں',
    subhead: 'ماخذ: ______   |   حوالہ / لنک: ______   |   تصدیق کی حیثیت: زیرِ جائزہ',
    body: filler(4),
    span: span,
    bodyCols: span >= 3 ? 2 : 1,
    headSize: 26,
    boxed: true,
    borderColor: accent,
    borderW: 1.8,
  );
}

/// اندرونی صفحہ: v 0 کلاسیکل، 1 جدید (کارڈ)، 2 تجزیاتی
NPage _secPage(String title, Color accent, int v, {Color? card}) {
  Block st(int span,
      {String h = 'خبر کی سرخی یہاں لکھیں',
      double hs = 22,
      bool photo = false,
      int cols = 1,
      int n = 3}) {
    final b = newStory(span, head: h, hs: hs, photo: photo, cols: cols, n: n);
    if (card != null) {
      b.bg = card;
      b.boxed = true;
      b.borderColor = accent;
      b.borderW = 1.5;
    }
    return b;
  }

  if (v == 1) {
    return NPage(section: title, showMast: false, rows: [
      Band(flex: 1, blocks: [newSection(6, title, accent)]),
      Band(flex: 5, blocks: [
        st(6, h: 'خصوصی رپورٹ: نمایاں سرخی', hs: 44, photo: true, cols: 3, n: 5),
      ]),
      Band(flex: 3, blocks: [
        st(2, photo: true),
        st(2, photo: true),
        st(2, photo: true),
      ]),
      Band(flex: 3, blocks: [st(3), st(3)]),
    ]);
  }
  if (v == 2) {
    return NPage(section: title, showMast: false, rows: [
      Band(flex: 1, blocks: [newSection(6, title, accent)]),
      Band(flex: 5, blocks: [newArticle(3), newArticle(3)]),
      Band(flex: 5, blocks: [newArticle(2), newArticle(2), newArticle(2)]),
    ]);
  }
  return NPage(section: title, showMast: false, rows: [
    Band(flex: 1, blocks: [newSection(6, title, accent)]),
    Band(flex: 5, blocks: [
      st(4, h: 'اس صفحے کی بڑی خبر', hs: 36, photo: true, cols: 2, n: 5),
      st(2, hs: 22, n: 5),
    ]),
    Band(flex: 3, blocks: [st(2, hs: 20), st(2, hs: 20), st(2, hs: 20)]),
    Band(flex: 3, blocks: [st(3, photo: true, hs: 20), st(3, hs: 20)]),
  ]);
}

/// سیاہ (یا رنگین) سرخی کی پٹی والی گھنی اخباری خبر
Block _bar(
  int span,
  Color c, {
  String head = 'خبر کی سرخی یہاں لکھیں',
  double hs = 20,
  bool photo = false,
  int cols = 1,
  int n = 3,
  int pf = 3,
}) {
  final b = newStory(span, head: head, hs: hs, photo: photo, cols: cols, n: n);
  b.dark = true;
  b.color = c;
  b.headAlign = 1;
  b.bodySize = 11;
  b.photoFlex = pf;
  return b;
}

List<Band> _denseRows(int v, Color c) {
  Band r(int flex, List<Block> b) => Band(flex: flex, blocks: b);
  switch (v % 3) {
    case 0:
      return [
        r(9, [_bar(2, c, n: 5), _bar(3, c, photo: true, hs: 22, cols: 1, n: 5), _bar(3, c, photo: true, hs: 22, n: 5)]),
        r(8, [_bar(2, c), _bar(2, c, photo: true), _bar(2, c), _bar(2, c)]),
        r(8, [_bar(3, c, photo: true, hs: 22), _bar(2, c), _bar(3, c, hs: 22, n: 5)]),
        r(8, [_bar(2, c), _bar(2, c), _bar(2, c, photo: true), _bar(2, c)]),
        r(8, [_bar(4, c, photo: true, hs: 26, cols: 2, n: 5), _bar(2, c), _bar(2, c, photo: true)]),
      ];
    case 1:
      return [
        r(9, [_bar(3, c, photo: true, hs: 22, n: 5), _bar(2, c, n: 5), _bar(3, c, hs: 22, n: 5)]),
        r(8, [_bar(2, c, photo: true), _bar(2, c), _bar(2, c), _bar(2, c, photo: true)]),
        r(8, [_bar(2, c), _bar(4, c, photo: true, hs: 26, cols: 2, n: 5), _bar(2, c)]),
        r(8, [_bar(3, c), _bar(3, c, photo: true), _bar(2, c)]),
        r(8, [_bar(2, c), _bar(2, c, photo: true), _bar(2, c), _bar(2, c)]),
      ];
    default:
      return [
        r(9, [_bar(2, c, photo: true), _bar(3, c, hs: 22, n: 5), _bar(3, c, photo: true, hs: 22, n: 5)]),
        r(8, [_bar(2, c), _bar(2, c), _bar(2, c), _bar(2, c, photo: true)]),
        r(8, [_bar(3, c, photo: true, hs: 22), _bar(3, c, hs: 22, n: 5), _bar(2, c)]),
        r(8, [_bar(2, c, photo: true), _bar(2, c), _bar(2, c), _bar(2, c)]),
        r(8, [_bar(2, c), _bar(3, c, photo: true), _bar(3, c, hs: 22)]),
      ];
  }
}

List<Band> _frontRows(int v, Color bar, Band Function(int, List<Block>) r) {
  const red = Color(0xFFC62828);
    Block small(String h) => _bar(2, red, head: h, hs: 15, photo: true, n: 2, pf: 3)
      ..bodySize = 10;
    final big0 = newStory(8, head: 'جلی سرخی: آج کی سب سے بڑی خبر یہاں لکھیں', hs: 38, n: 3)
      ..headAlign = 1
      ..bodySize = 12;
    if (v == 0) return [
      r(6, [
        _bar(5, bar, head: 'اوپر کی نمایاں سرخی یہاں لکھیں', hs: 30, n: 4),
        newAd(3),
      ]),
      r(7, [small('خاص خبر 1'), small('خاص خبر 2'), small('خاص خبر 3'), small('خاص خبر 4')]),
      r(9, [big0]),
      r(10, [
        _bar(2, bar, photo: true, hs: 17, n: 5),
        _bar(4, bar, photo: true, hs: 30, cols: 2, n: 8, pf: 4),
        _bar(2, bar, hs: 18, n: 5, photo: true),
      ]),
      r(8, [
        _bar(2, bar, photo: true, hs: 18, n: 4),
        _bar(3, bar, photo: true, hs: 24, n: 4),
        _bar(3, bar, hs: 24, n: 5),
      ]),
      r(8, [
        _bar(3, bar, hs: 24, photo: true, n: 4),
        _bar(2, bar, hs: 18, n: 4),
        _bar(3, bar, hs: 24, photo: true, cols: 1, n: 4),
      ]),
      r(8, [
        _bar(2, bar, photo: true, hs: 18, n: 3),
        _bar(2, bar, photo: true, hs: 18, n: 3),
        _bar(2, bar, photo: true, hs: 18, n: 3),
        _bar(2, bar, photo: true, hs: 18, n: 3),
      ]),
    ];
  Block big(String h, double hs) => newStory(8, head: h, hs: hs, n: 3)
    ..headAlign = 1
    ..bodySize = 12;
  Block sm(int span, {bool photo = true, double hs = 18, int n = 4}) =>
      _bar(span, bar, photo: photo, hs: hs, n: n);
  if (v == 1) {
    return [
      r(5, [newAd(2), _bar(6, bar, head: 'اوپر کی خاص خبر', hs: 22, n: 3)]),
      r(6, [_bar(8, bar, head: 'پوری چوڑائی کی سرخی یہاں لکھیں', hs: 32, n: 2)]),
      r(15, [
        newStory(2, head: 'اہم خبریں', hs: 18, n: 12)
          ..boxed = true
          ..bodySize = 10.5,
        big('جلی سرخی: آج کی سب سے بڑی خبر', 38),
      ]),
      r(5, [_bar(8, bar, head: 'ذیلی بڑی سرخی یہاں لکھیں', hs: 30, n: 2)]),
      r(22, [newAd(3), sm(3, hs: 26, n: 8), sm(2, photo: false, n: 8)]),
      r(9, [sm(3, hs: 22), sm(2, photo: false), sm(3, hs: 22)]),
      r(7, [newAd(8)]),
    ];
  }
  if (v == 2) {
    return [
      r(4, [_bar(8, red, head: 'سرخ پٹی کی سرخی یہاں لکھیں', hs: 22, n: 1)]),
      r(8, [_bar(8, bar, head: 'پوری چوڑائی کی سرخی یہاں لکھیں', hs: 38, n: 3)]),
      r(12, [sm(3, hs: 22, n: 3), sm(5, hs: 30, n: 5)]),
      r(15, [
        newStory(2, head: 'اہم خبریں', hs: 16, n: 10)
          ..boxed = true
          ..bodySize = 10.5,
        big('جلی سرخی: آج کی سب سے بڑی خبر', 36),
      ]),
      r(9, [sm(3, hs: 22), sm(5, hs: 28, n: 5)]),
      r(9, [sm(5, hs: 28, n: 5), sm(3, hs: 22)]),
      r(8, [sm(2, hs: 14, n: 2), sm(2, hs: 14, n: 2), sm(2, hs: 14, n: 2), sm(2, hs: 14, n: 2)]),
    ];
  }
  if (v == 5) {
    Block head(int span, String h, double hs) => newStory(span, head: h, hs: hs, n: 3)
      ..headAlign = 1
      ..bodySize = 12;
    Block tiny(String h) => _bar(1, red, head: h, hs: 11, photo: true, n: 1);
    return [
      r(4, [
        newStory(1, head: 'راہِ ہدایت', hs: 12, n: 6)
          ..boxed = true
          ..bodySize = 9,
        tiny('خبر 1'), tiny('خبر 2'), tiny('خبر 3'), tiny('خبر 4'), tiny('خبر 5'),
        _bar(2, red, head: 'خبر 6', hs: 12, photo: true, n: 1),
      ]),
      r(8, [_bar(8, bar, head: 'اوپر کی اہم خبر کی سرخی یہاں لکھیں', hs: 34, cols: 3, n: 6)]),
      r(13, [
        sm(2, hs: 16, n: 6),
        head(6, 'جلی سرخی: آج کی سب سے بڑی خبر', 38),
      ]),
      r(9, [_bar(8, bar, head: 'ذیلی سرخی یہاں لکھیں', hs: 20, cols: 4, n: 12)]),
      r(14, [sm(2, hs: 18, n: 8), _bar(4, bar, photo: true, cols: 2, hs: 24, n: 10, pf: 4), sm(2, hs: 18, n: 8)]),
      r(11, [_bar(5, bar, photo: true, cols: 2, hs: 26, n: 8), _bar(3, bar, hs: 22, n: 8)]),
      r(11, [sm(2, hs: 18, n: 6), _bar(3, bar, hs: 22, n: 8), sm(3, hs: 22, n: 6)]),
      r(11, [sm(3, hs: 22, n: 6), _bar(5, bar, photo: true, cols: 2, hs: 26, n: 8)]),
      r(11, [sm(2, hs: 18, n: 6), sm(4, hs: 24, n: 8), sm(2, hs: 18, n: 6)]),
    ];
  }
  if (v == 4) {
    Block head(int span, String h, double hs) => newStory(span, head: h, hs: hs, n: 3)
      ..headAlign = 1
      ..bodySize = 12;
    return [
      r(4, [
        _bar(2, red, head: 'خاص خبر 1', hs: 12, photo: true, n: 1),
        _bar(2, red, head: 'خاص خبر 2', hs: 12, photo: true, n: 1),
        _bar(2, red, head: 'خاص خبر 3', hs: 12, photo: true, n: 1),
        _bar(2, red, head: 'خاص خبر 4', hs: 12, photo: true, n: 1),
      ]),
      r(9, [
        newStory(2, head: 'ہدایت / خصوصی باکس', hs: 16, n: 9)
          ..boxed = true
          ..bodySize = 10.5,
        _bar(6, bar, head: 'اوپر کی بڑی خبر کی سرخی یہاں لکھیں', hs: 42, n: 6),
      ]),
      r(10, [
        sm(2, hs: 16, n: 5),
        head(6, 'جلی سرخی: آج کی سب سے بڑی خبر', 38),
      ]),
      r(14, [
        sm(2, hs: 16, n: 8),
        _bar(4, bar, photo: true, cols: 2, hs: 26, n: 10, pf: 4),
        newPrayer(2),
      ]),
      r(8, [newAd(2), _bar(6, bar, photo: true, cols: 3, hs: 30, n: 10)]),
      r(12, [
        _bar(5, bar, photo: true, cols: 2, hs: 24, n: 8),
        _bar(3, bar, photo: true, hs: 20, n: 6),
      ]),
      r(10, [sm(2, hs: 18), sm(4, hs: 26, n: 6), sm(2, hs: 18)]),
      r(9, [sm(3, hs: 22), newAd(2), sm(3, hs: 22)]),
    ];
  }
  return [
    r(5, [sm(2, hs: 12, n: 1), sm(2, hs: 12, n: 1), sm(2, hs: 12, n: 1), sm(2, hs: 12, n: 1)]),
    r(7, [_bar(8, bar, head: 'پوری چوڑائی کی سرخی یہاں لکھیں', hs: 34, n: 3)]),
    r(16, [sm(2, hs: 16, n: 6), big('جلی سرخی: آج کی سب سے بڑی خبر', 38)]),
    r(10, [sm(2, hs: 18), sm(4, hs: 28, n: 6), sm(2, hs: 18)]),
    r(9, [sm(3, hs: 22), sm(2, photo: false), sm(3, hs: 22)]),
    r(9, [sm(2, hs: 18), sm(3, hs: 22), sm(3, hs: 22)]),
  ];
}

void _applyDense(Paper p, int kind) {
  final m = p.m;
  p.cols = 8;
  const mastColors = [
    Color(0xFF2E7D32),
    Color(0xFF1B5E20),
    Color(0xFF212121),
    Color(0xFF2E7D32),
  ];
  const barColors = [
    Color(0xFF000000),
    Color(0xFF0D47A1),
    Color(0xFF000000),
    Color(0xFF1A237E),
  ];
  final front = kind >= 7;
  final extra = (kind >= 11 && kind <= 30) || (kind >= 33 && kind <= 52);
  final vip = kind == 31 || kind == 32;
  final k = front ? 0 : kind - 3;
  final extraColor = kind >= 33
      ? _morePalColors[(kind - 33) ~/ 4]
      : _palColors[((kind - 11) ~/ 4).clamp(0, _palColors.length - 1)];
  final bar = extra ? extraColor : barColors[k];
  m.color = extra ? extraColor : mastColors[k];
  m.nameColor = _white;
  m.font = 0;
  m.style = 4;
  m.emblem = -1;
  m.height = 170;
  m.nameSize = 90;
  m.tagline = '';
  m.verse = 'ہمارے لیے اللہ ہی کافی ہے اور وہی سب سے بہتر کارساز ہے';
  m.banner = 'یہاں سرخ بینر کی جلی سرخی لکھیں';
  m.address = 'THE DAILY RAHGEER';
  m.editor = 'چیف ایڈیٹر: ____________    ایڈیٹر: ____________';
  m.issue = 'جلد 1   شمارہ 1';
  m.price = 'قیمت 30 روپے';
  m.hijri = '';
  m.weather = '';
  p.pageColor = _white;
  p.lineColor = _black;

  Band r(int flex, List<Block> b) => Band(flex: flex, blocks: b);
  final pages = <NPage>[];
  // صفحہ اول
  pages.add(NPage(rows: [
    r(7, [
      _bar(5, bar, hs: 34, photo: true, cols: 3, n: 6, pf: 4),
      _bar(3, bar, hs: 26, photo: true, n: 5),
    ]),
    r(12, [
      newStory(2, head: 'مختصر خبریں', hs: 16, n: 8)
        ..boxed = true
        ..bodySize = 10.5,
      _bar(6, bar, head: 'جلی سرخی: سب سے بڑی خبر', hs: 78, cols: 4, n: 10),
    ]),
    r(8, [
      _bar(3, bar, hs: 24, photo: true, n: 4),
      _bar(3, bar, hs: 24, photo: true, n: 4),
      _bar(2, bar, hs: 22, n: 4),
    ]),
    r(8, [
      _bar(2, bar, hs: 22, n: 4),
      _bar(4, bar, hs: 30, photo: true, cols: 2, n: 6, pf: 4),
      _bar(2, bar, hs: 22, n: 4),
    ]),
    r(8, [
      _bar(3, bar, hs: 24, photo: true, n: 4),
      _bar(2, bar, hs: 22, n: 4),
      _bar(3, bar, hs: 24, photo: true, n: 4),
    ]),
    r(7, [
      newAd(2),
      _bar(4, bar, hs: 24, photo: true, cols: 2, n: 4),
      _bar(2, bar, hs: 22, n: 4),
    ]),
  ]));
  // صفحہ 2: شہر کی خبریں
  pages.add(NPage(section: 'شہر کی خبریں', showMast: false, rows: _denseRows(0, bar)));
  // صفحہ 3: خبریں اور بڑا اشتہار
  pages.add(NPage(section: 'علاقائی خبریں', showMast: false, rows: [
    ..._denseRows(1, bar).take(3),
    Band(flex: 20, blocks: [newAd(8)]),
  ]));
  pages.add(NPage(section: 'قومی خبریں', showMast: false, rows: _denseRows(2, bar)));
  pages.add(NPage(section: 'اداریہ و کالم', showMast: false, rows: [
    r(10, [newEditorial(5), newAuthor(3)]),
    r(9, [newAuthor(2), newAuthor(2), newAuthor(2), newAuthor(2)]),
    ..._denseRows(0, bar).take(2),
  ]));
  pages.add(NPage(section: 'کاروبار و معیشت', showMast: false, rows: _denseRows(1, bar)));
  pages.add(NPage(section: 'کھیل', showMast: false, rows: _denseRows(2, bar)));
  pages.add(NPage(section: 'آخری صفحہ', showMast: false, rows: [
    ..._denseRows(0, bar).take(3),
    Band(flex: 18, blocks: [newAd(8)]),
  ]));
  if (front) {
    final layout = kind >= 33
        ? (kind - 33) % 4
        : (kind == 32 ? 5 : vip ? 4 : (extra ? (kind - 11) % 4 : kind - 7));
    pages[0] = NPage(rows: _frontRows(layout, bar, r));
    if (!extra) {
      p.m.color = _white;
      p.m.nameColor = _black;
    }
    p.m.banner = '';
  }
  if (vip) {
    p.sizeKey = kSizeBroad;
    p.m.tagline = 'حق کی آواز';
  }
  p.pages = pages;
}

void applyEdition(Paper p, int kind) {
  if (kind >= 3) {
    p.m.date = todayText();
    p.m.day = todayDay();
    _applyDense(p, kind);
    fillRealistic(p);
    return;
  }
  final m = p.m;
  m.date = todayText();
  m.day = todayDay();
  p.cols = 6;
  final pages = <NPage>[];
  if (kind == 0) {
    const accent = Color(0xFF0D47A1);
    m.color = accent;
    m.nameColor = accent;
    m.font = 0;
    m.style = 2;
    m.emblem = -1;
    m.tagline = 'RAHGEER — اردو کا باوقار روزنامہ';
    m.height = 150;
    p.pageColor = _white;
    p.lineColor = _black;
    pages.add(NPage(rows: [
      Band(flex: 1, blocks: [
        newSection(2, 'قومی خبریں', accent),
        newSection(2, 'بین الاقوامی خبریں', accent),
        newSection(2, 'کھیل و ادب', accent),
      ]),
      Band(flex: 7, blocks: [
        newStory(4, head: 'مرکزی خبر کی بڑی سرخی', hs: 56, photo: true, cols: 2, n: 6),
        newStory(2, head: 'مختصر خبریں', hs: 22, n: 6)..boxed = true,
      ]),
      Band(flex: 4, blocks: [
        newStory(2, hs: 24, photo: true, n: 3),
        newStory(2, hs: 24, n: 3),
        newStory(2, hs: 24, photo: true, n: 3),
      ]),
    ]));
    pages.add(NPage(section: 'اداریہ اور کالم', showMast: false, rows: [
      Band(flex: 1, blocks: [newSection(6, 'اداریہ اور کالم', accent)]),
      Band(flex: 6, blocks: [newEditorial(4), newAuthor(2)]),
      Band(flex: 4, blocks: [newAuthor(2), newAuthor(2), newAuthor(2)]),
    ]));
    for (final t in const [
      'قومی خبریں',
      'بین الاقوامی خبریں',
      'مقامی و علاقائی خبریں',
      'تعلیم و معاشرہ',
      'کاروبار و معیشت',
      'کھیل اور ادب',
    ]) {
      pages.add(_secPage(t, accent, 0));
    }
  } else if (kind == 1) {
    const accent = Color(0xFF1B5E20);
    m.color = accent;
    m.nameColor = _white;
    m.font = 0;
    m.style = 3;
    m.emblem = -1;
    m.tagline = 'RAHGEER — جدید، تیز، باخبر';
    m.height = 150;
    p.pageColor = const Color(0xFFF6F8F6);
    p.lineColor = const Color(0xFFB0BEC5);
    const card = Color(0xFFE8F5E9);
    pages.add(NPage(rows: [
      Band(flex: 2, blocks: [newBreaking(6)]),
      Band(flex: 1, blocks: [
        newSection(2, 'قومی', const Color(0xFF1B5E20)),
        newSection(2, 'عالمی', const Color(0xFF283593)),
        newSection(2, 'کھیل', const Color(0xFFE65100)),
      ]),
      Band(flex: 7, blocks: [
        newStory(4, head: 'مرکزی خبر کی نمایاں سرخی', hs: 52, photo: true, cols: 2, n: 5)
          ..bg = card
          ..boxed = true
          ..borderColor = accent,
        newStory(2, head: 'سائیڈ پینل: مختصر خبریں', hs: 22, n: 6)
          ..bg = Colors.white
          ..boxed = true
          ..borderColor = accent,
      ]),
      Band(flex: 4, blocks: [
        newStory(2, hs: 22, photo: true, n: 2)..bg = const Color(0xFFE8F5E9),
        newStory(2, hs: 22, photo: true, n: 2)..bg = const Color(0xFFFFF8E1),
        newStory(2, hs: 22, photo: true, n: 2)..bg = const Color(0xFFE3F2FD),
      ]),
    ]));
    const names = [
      'قومی خبریں',
      'عالمی خبریں',
      'سیاست و حکومت',
      'تعلیم و تحقیق',
      'کاروبار و معیشت',
      'صحت و سائنس',
      'اسلامی معلومات',
      'کھیل و تفریح',
      'ادبی و سماجی مضامین',
    ];
    const cols = [
      Color(0xFF1B5E20),
      Color(0xFF283593),
      Color(0xFF455A64),
      Color(0xFF6A1B9A),
      Color(0xFF00695C),
      Color(0xFF00838F),
      Color(0xFF2E7D32),
      Color(0xFFE65100),
      Color(0xFFC62828),
    ];
    for (var i = 0; i < names.length; i++) {
      pages.add(_secPage(names[i], cols[i], 1, card: _white));
    }
  } else {
    const blue = Color(0xFF1A237E);
    const maroon = Color(0xFF7B1F2B);
    m.color = blue;
    m.nameColor = _white;
    m.font = 2;
    m.style = 1;
    m.emblem = -1;
    m.tagline = 'RAHGEER — سنجیدہ صحافت، تجزیہ اور تحقیق';
    m.height = 150;
    p.pageColor = const Color(0xFFFFF9EC);
    p.lineColor = blue;
    pages.add(NPage(rows: [
      Band(flex: 1, blocks: [newSection(6, 'اہم ترین خبریں', maroon)]),
      Band(flex: 6, blocks: [
        newStory(4, head: 'نمایاں مرکزی سرخی', hs: 46, photo: true, cols: 2, n: 5),
        newEditorial(2)
          ..headline = 'اداریہ: تعارف'
          ..color = maroon
          ..body = filler(2),
      ]),
      Band(flex: 4, blocks: [
        _research(3, blue),
        newStory(3, head: 'دن کے اہم واقعات', hs: 24, n: 4)
          ..boxed = true
          ..borderColor = maroon,
      ]),
    ]));
    pages.add(NPage(section: 'اداریہ', showMast: false, rows: [
      Band(flex: 1, blocks: [newSection(6, 'اداریہ', maroon)]),
      Band(flex: 7, blocks: [
        newStory(4, head: 'اداریہ: سنجیدہ عنوان', hs: 40, cols: 2, n: 8),
        newArticle(2),
      ]),
      Band(flex: 3, blocks: [newAuthor(3), newAuthor(3)]),
    ]));
    pages.add(_secPage('قومی تجزیہ', blue, 2));
    pages.add(_secPage('عالمی تجزیہ', blue, 2));
    pages.add(NPage(section: 'تحقیقی رپورٹس', showMast: false, rows: [
      Band(flex: 1, blocks: [newSection(6, 'تحقیقی رپورٹس', maroon)]),
      Band(flex: 5, blocks: [_research(3, blue), _research(3, blue)]),
      Band(flex: 5, blocks: [_research(3, maroon), _research(3, maroon)]),
    ]));
    const colNames = [
      'حرفِ حق',
      'آئینۂ حالات',
      'منظرنامہ',
      'زاویۂ نظر',
      'قومی مکالمہ',
      'معیشت نامہ',
      'سماجی شعور',
      'دین و دانش',
    ];
    pages.add(NPage(section: 'مستقل کالم', showMast: false, rows: [
      Band(flex: 1, blocks: [newSection(6, 'مستقل کالم', maroon)]),
      Band(flex: 5, blocks: [
        for (var i = 0; i < 4; i++) _author(2, colNames[i], blue),
      ]),
      Band(flex: 5, blocks: [
        for (var i = 4; i < 8; i++) _author(2, colNames[i], maroon),
      ]),
    ]));
    pages.add(_secPage('ادب و ثقافت', blue, 2));
    pages.add(_secPage('خصوصی مضامین', maroon, 2));
  }
  p.pages = pages;
}

// ===========================================================================
//  محفوظ کرنا / کھولنا (پروجیکٹ مینجمنٹ) اور ایکسپورٹ کے مددگار
// ===========================================================================

String _encodeJson(Map<String, dynamic> m) => jsonEncode(m);

Map<String, dynamic> _decodeJson(String s) =>
    Map<String, dynamic>.from(jsonDecode(s) as Map);

Future<Directory> _sub(String name) async {
  final base = await getApplicationDocumentsDirectory();
  final d = Directory('${base.path}/$name');
  if (!await d.exists()) await d.create(recursive: true);
  return d;
}

Future<void> saveProject(Paper p, {String dir = 'projects'}) async {
  final d = await _sub(dir);
  p.updated = DateTime.now().millisecondsSinceEpoch;
  final text = await compute(_encodeJson, p.toJson());
  await File('${d.path}/${p.id}.json').writeAsString(text);
  await File('${d.path}/${p.id}.meta').writeAsString(jsonEncode({
    'id': p.id,
    'title': p.title,
    'updated': p.updated,
    'pages': p.pages.length,
    'news': p.news.length,
    'date': p.m.date,
    'issue': p.m.issue,
  }));
}

Future<List<Map<String, dynamic>>> listProjects({String dir = 'projects'}) async {
  final d = await _sub(dir);
  final out = <Map<String, dynamic>>[];
  await for (final f in d.list()) {
    if (f is File && f.path.endsWith('.meta')) {
      try {
        out.add(Map<String, dynamic>.from(
            jsonDecode(await f.readAsString()) as Map));
      } catch (_) {}
    }
  }
  out.sort((a, b) =>
      ((b['updated'] ?? 0) as num).compareTo((a['updated'] ?? 0) as num));
  return out;
}

Future<Paper?> loadProject(String id, {String dir = 'projects'}) async {
  try {
    final d = await _sub(dir);
    final text = await File('${d.path}/$id.json').readAsString();
    final map = await compute(_decodeJson, text);
    return Paper.fromJson(map);
  } catch (_) {
    return null;
  }
}

Future<void> deleteProject(String id, {String dir = 'projects'}) async {
  final d = await _sub(dir);
  for (final ext in ['json', 'meta']) {
    final f = File('${d.path}/$id.$ext');
    if (await f.exists()) await f.delete();
  }
}

Future<Paper?> duplicateProject(String id, {String dir = 'projects'}) async {
  final p = await loadProject(id, dir: dir);
  if (p == null) return null;
  p.id = newId();
  p.title = '${p.title} (نقل)';
  await saveProject(p, dir: dir);
  return p;
}

Future<void> saveMastTemplate(Mast m) async {
  final d = await _sub('settings');
  await File('${d.path}/mast.json').writeAsString(jsonEncode(m.toJson()));
}

Future<Mast?> loadMastTemplate() async {
  try {
    final d = await _sub('settings');
    final f = File('${d.path}/mast.json');
    if (!await f.exists()) return null;
    return Mast.fromJson(
        Map<String, dynamic>.from(jsonDecode(await f.readAsString()) as Map));
  } catch (_) {
    return null;
  }
}

// ---------------------------- ایکسپورٹ ------------------------------------

Uint8List _encodeJpg(Map<String, dynamic> a) {
  final w = a['w'] as int;
  final h = a['h'] as int;
  final rgba = a['rgba'] as Uint8List;
  final q = a['q'] as int;
  final im = img.Image.fromBytes(
    width: w,
    height: h,
    bytes: rgba.buffer,
    numChannels: 4,
  );
  return Uint8List.fromList(img.encodeJpg(im, quality: q));
}

Future<Uint8List> captureBoundary(
  GlobalKey key, {
  required double pixelRatio,
  required bool jpg,
  int quality = 88,
}) async {
  final boundary =
      key.currentContext!.findRenderObject() as RenderRepaintBoundary;
  final ui.Image image = await boundary.toImage(pixelRatio: pixelRatio);
  try {
    if (!jpg) {
      final bd = await image.toByteData(format: ui.ImageByteFormat.png);
      return bd!.buffer.asUint8List();
    }
    final bd = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    return await compute<Map<String, dynamic>, Uint8List>(
      _encodeJpg,
      <String, dynamic>{
        'rgba': bd!.buffer.asUint8List(),
        'w': image.width,
        'h': image.height,
        'q': quality,
      },
    );
  } finally {
    image.dispose();
  }
}

Future<Uint8List> imagesToPdf(
  List<Uint8List> imgs,
  PdfPageFormat fmt, {
  required bool contain,
}) async {
  final doc = pw.Document();
  for (final data in imgs) {
    final image = pw.MemoryImage(data);
    doc.addPage(
      pw.Page(
        pageFormat: fmt,
        margin: pw.EdgeInsets.zero,
        build: (ctx) => contain
            ? pw.Center(
                child: pw.Image(
                  image,
                  width: fmt.width,
                  height: fmt.height,
                  fit: pw.BoxFit.contain,
                ),
              )
            : pw.Image(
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

Future<void> shareImages(List<Uint8List> imgs, String ext) async {
  final dir = await getTemporaryDirectory();
  final files = <XFile>[];
  for (var i = 0; i < imgs.length; i++) {
    final f = File('${dir.path}/akhbar_${i + 1}.$ext');
    await f.writeAsBytes(imgs[i]);
    files.add(XFile(f.path));
  }
  await Share.shareXFiles(files, text: 'اخبار');
}

Future<void> saveCustomColors() async {
  try {
    final d = await _sub('settings');
    await File('${d.path}/colors.json')
        .writeAsString(jsonEncode(gCustomColors.map((c) => c.value).toList()));
  } catch (_) {}
}

Future<void> loadCustomColors() async {
  try {
    final d = await _sub('settings');
    final f = File('${d.path}/colors.json');
    if (!await f.exists()) return;
    final l = jsonDecode(await f.readAsString()) as List;
    gCustomColors = l.whereType<int>().map((v) => Color(v)).toList();
  } catch (_) {}
}


// پسندیدہ فہرست (ٹیمپلیٹس اور ڈیزائن)
Future<Set<String>> loadFavs() async {
  try {
    final d = await _sub('settings');
    final f = File('${d.path}/fav.json');
    if (!await f.exists()) return {};
    return (jsonDecode(await f.readAsString()) as List).map((e) => '$e').toSet();
  } catch (_) {
    return {};
  }
}

Future<void> saveFavs(Set<String> s) async {
  final d = await _sub('settings');
  await File('${d.path}/fav.json').writeAsString(jsonEncode(s.toList()));
}

/// موجودہ اخبار کی مکمل نئی کاپی (اصل کو چھیڑے بغیر)
Paper clonePaper(Paper p) {
  final c = Paper.fromJson(Map<String, dynamic>.from(jsonDecode(jsonEncode(p.toJson())) as Map));
  c.id = newId();
  return c;
}

// ===========================================================================
//  اخبار کے صفحے کی تصویر (اسکرین پر بھی، PDF / تصویر میں بھی یہی)
// ===========================================================================

TextAlign headAlignOf(int a) =>
    a == 1 ? TextAlign.center : (a == 2 ? TextAlign.left : TextAlign.right);

TextAlign bodyAlignOf(int a) => a == 1
    ? TextAlign.right
    : (a == 2
        ? TextAlign.center
        : (a == 3 ? TextAlign.left : TextAlign.justify));

Color textColorFor(Block b) =>
    b.bg.computeLuminance() < 0.4 ? Colors.white : Colors.black;

class PaperView extends StatelessWidget {
  const PaperView({
    super.key,
    required this.paper,
    required this.pageIndex,
    required this.selBand,
    required this.selBlock,
    required this.selMast,
    required this.export,
    required this.onBlock,
    required this.onMast,
    required this.onEmpty,
    this.onDrop,
    this.grid = false,
  });

  final Paper paper;
  final int pageIndex;
  final int? selBand;
  final int? selBlock;
  final bool selMast;
  final bool export;
  final void Function(int, int) onBlock;
  final VoidCallback onMast;
  final VoidCallback onEmpty;
  final void Function(int fb, int fi, int tb, int ti, int zone)? onDrop;
  final bool grid;

  @override
  Widget build(BuildContext context) {
    final pg = paper.pages[pageIndex];
    final ratio = paperRatio(paper);
    final bands = <Widget>[];
    for (var b = 0; b < pg.rows.length; b++) {
      final band = pg.rows[b];
      final blocks = <Widget>[];
      for (var i = 0; i < band.blocks.length; i++) {
        final blk = band.blocks[i];
        final sel = !export && selBand == b && selBlock == i;
        final lc = paper.lineColor;
        Widget cell = Container(
          decoration: BoxDecoration(
            color: _bgOf(blk),
            border: Border(
              top: b > 0 ? BorderSide(width: 1.2, color: lc) : BorderSide.none,
              left: i < band.blocks.length - 1
                  ? BorderSide(width: 0.8, color: lc)
                  : BorderSide.none,
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Padding(
                padding: blk.fill
                    ? EdgeInsets.zero
                    : EdgeInsets.symmetric(
                        horizontal: paper.gap,
                        vertical: 5,
                      ),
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
              if (!export && onDrop != null) _targets(b, i),
            ],
          ),
        );
        if (!export && onDrop != null) {
          cell = LongPressDraggable<List<int>>(
            data: [b, i],
            delay: const Duration(milliseconds: 350),
            dragAnchorStrategy: pointerDragAnchorStrategy,
            feedback: Material(
              color: Colors.transparent,
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 180),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1565C0),
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: const [
                      BoxShadow(blurRadius: 8, color: Colors.black38)
                    ],
                  ),
                  child: Text(
                    blk.headline.isEmpty ? 'یہ حصہ' : blk.headline,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 15),
                  ),
                ),
              ),
            ),
            childWhenDragging: Opacity(opacity: 0.3, child: cell),
            child: cell,
          );
        }
        blocks.add(
          Expanded(
            flex: math.max(1, (blk.weight * 1000).round()),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onBlock(b, i),
              child: cell,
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
      child: Stack(children: [
      GestureDetector(
        onTap: onEmpty,
        child: Container(
          width: kPageW,
          height: kPageW * ratio,
          color: paper.pageColor,
          padding: EdgeInsets.all(paper.margin),
          foregroundDecoration: paper.pageBorder
              ? BoxDecoration(
                  border: Border.all(width: 3, color: paper.lineColor))
              : null,
          child: Column(
            children: [
              if (paper.header.isNotEmpty)
                SizedBox(
                  height: 22,
                  child: Center(
                    child: Text(paper.header, style: nast(11, bold: true, height: 1.4)),
                  ),
                ),
              pg.showMast ? _masthead() : _strip(pg),
              const SizedBox(height: 4),
              ...bands,
              if (paper.pageNos)
                SizedBox(
                  height: 24,
                  child: Center(
                    child: Text(
                      pageNoText(pageIndex + 1, paper.pageNoStyle),
                      style: nast(13, bold: true, height: 1.4),
                    ),
                  ),
                ),
              if (paper.footer.isNotEmpty)
                SizedBox(
                  height: 20,
                  child: Center(
                    child: Text(paper.footer, style: nast(10.5, height: 1.4)),
                  ),
                ),
            ],
          ),
        ),
      ),
      if (paper.watermark.isNotEmpty)
        Positioned.fill(
          child: IgnorePointer(
            child: Center(
              child: Transform.rotate(
                angle: -0.6,
                child: Opacity(
                  opacity: 0.09,
                  child: Text(
                    paper.watermark,
                    style: nast(150, bold: true, height: 1.2),
                  ),
                ),
              ),
            ),
          ),
        ),
      if (grid && !export)
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(painter: _GridPainter()),
          ),
        ),
      ]),
    );
  }

  Widget _zone(int b, int i, int zone, Alignment al) {
    return Expanded(
      child: DragTarget<List<int>>(
        onWillAcceptWithDetails: (d) => !(d.data[0] == b && d.data[1] == i),
        onAcceptWithDetails: (d) => onDrop!(d.data[0], d.data[1], b, i, zone),
        builder: (context, cand, rej) {
          if (cand.isEmpty) return const SizedBox.expand();
          final horizontal = zone >= 2;
          return Container(
            color: const Color(0x331565C0),
            alignment: al,
            child: Container(
              width: horizontal ? 8 : double.infinity,
              height: horizontal ? double.infinity : 8,
              color: const Color(0xFF1565C0),
            ),
          );
        },
      ),
    );
  }

  Widget _targets(int b, int i) {
    return Column(
      children: [
        Expanded(flex: 3, child: Row(children: [_zone(b, i, 0, Alignment.topCenter)])),
        Expanded(
          flex: 4,
          child: Row(
            children: [
              _zone(b, i, 3, Alignment.centerRight),
              _zone(b, i, 2, Alignment.centerLeft),
            ],
          ),
        ),
        Expanded(flex: 3, child: Row(children: [_zone(b, i, 1, Alignment.bottomCenter)])),
      ],
    );
  }

  Color _bgOf(Block b) => b.bg.value == 0xFFFFFFFF ? paper.pageColor : b.bg;

  Color _tcFor(Block b) =>
      b.textColor ??
      (_bgOf(b).computeLuminance() < 0.4 ? Colors.white : Colors.black);

  Widget _strip(NPage pg) {
    final m = paper.m;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onMast,
      child: Container(
        height: 42,
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(width: 3, color: paper.lineColor),
            bottom: BorderSide(width: 1.5, color: paper.lineColor),
          ),
        ),
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                '${m.day} ${m.date}',
                style: nast(13, height: 1.4, font: m.font),
              ),
            ),
            Expanded(
              child: Center(
                child: Container(
                  color: m.color,
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: Text(
                    pg.section.isEmpty ? m.name : pg.section,
                    style: nast(20,
                        bold: true,
                        color: Colors.white,
                        height: 1.6,
                        font: m.font),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                m.name,
                style: nast(14, bold: true, height: 1.4, font: m.font),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _masthead() {
    final m = paper.m;
    final selected = !export && selMast;
    final info = <Widget>[
      Text('${m.day}  ${m.date}',
          style: nast(14, bold: true, height: 1.7, font: m.font)),
      if (m.issue.isNotEmpty)
        Text(m.issue, style: nast(14, height: 1.7, font: m.font)),
      if (m.price.isNotEmpty)
        Text(m.price, style: nast(14, height: 1.7, font: m.font)),
      if (m.editor.trim().isNotEmpty)
        Text(m.editor, style: nast(14, height: 1.7, font: m.font)),
      if (m.address.isNotEmpty)
        Text(m.address, style: nast(12, height: 1.7, font: m.font)),
      if (m.phone.isNotEmpty)
        Text(m.phone, style: nast(12, height: 1.7, font: m.font)),
    ];
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onMast,
      child: Container(
        decoration: BoxDecoration(
          color: selected ? const Color(0x221565C0) : null,
          border: Border(
            top: BorderSide(width: 3, color: paper.lineColor),
            bottom: BorderSide(width: 3, color: paper.lineColor),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (m.tagline.isNotEmpty)
              Container(
                width: double.infinity,
                height: 30,
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(width: 0.8)),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    m.tagline,
                    textAlign: TextAlign.center,
                    style: nast(14, bold: true, height: 1.8, font: m.font),
                  ),
                ),
              ),
            if (m.style == 4)
              _bigMast(m)
            else if (m.style >= 1)
              _realMast(m)
            else
            SizedBox(
              height: m.height,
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
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_hasLogo(m) && m.logoSide == 0) ...[
                                  _logoW(m)!,
                                  const SizedBox(width: 14),
                                ],
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      m.name,
                                      style: nast(m.nameSize,
                                          bold: true,
                                          color: m.nameColor,
                                          height: 1.5,
                                          font: m.font),
                                    ),
                                    if (m.city.isNotEmpty)
                                      Text(
                                        m.city,
                                        style: nast(m.subSize,
                                            bold: true,
                                            color: m.nameColor,
                                            height: 1.5,
                                            font: m.font),
                                      ),
                                  ],
                                ),
                                if (_hasLogo(m) && m.logoSide == 1) ...[
                                  const SizedBox(width: 14),
                                  _logoW(m)!,
                                ],
                              ],
                            ),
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
                          children: info,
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

  bool _hasLogo(Mast m) => m.logo != null || m.emblem >= 0;

  Widget? _logoW(Mast m) {
    if (m.logo != null) {
      return Image.memory(m.logo!,
          height: m.logoSize, fit: BoxFit.contain, cacheHeight: 400);
    }
    if (m.emblem >= 0 && m.emblem < kEmblems.length) {
      final d = m.logoSize;
      return Container(
        width: d,
        height: d,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: m.emblemColor, width: d * 0.05),
        ),
        child: Container(
          margin: EdgeInsets.all(d * 0.07),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: m.emblemColor, width: d * 0.015),
          ),
          child: Icon(kEmblems[m.emblem], size: d * 0.55, color: m.emblemColor),
        ),
      );
    }
    return null;
  }

  Widget _ear(List<String> lines,
      {bool leftSide = false, Color? c, bool border = true}) {
    final l = lines.where((e) => e.trim().isNotEmpty).toList();
    final m = paper.m;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        border: border
            ? Border.all(width: 1.5, color: paper.lineColor)
            : null,
      ),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < l.length; i++)
                Text(l[i],
                    textAlign: TextAlign.center,
                    style: nast(i == 0 ? 15 : 13,
                        bold: i == 0,
                        color: c ?? Colors.black,
                        height: 1.7,
                        font: m.font)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bigMast(Mast m) {
    final lc = paper.lineColor;
    final info = [m.day, m.date, m.hijri, m.issue, m.price]
        .where((e) => e.trim().isNotEmpty)
        .join('   ●   ');
    return SizedBox(
      height: m.height,
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Container(
              margin: const EdgeInsets.all(4),
              color: m.color,
              child: Column(
                children: [
                  Expanded(
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_hasLogo(m)) ...[
                                _logoW(m)!,
                                const SizedBox(width: 8),
                              ],
                              Text(
                                m.name,
                                style: nast(m.nameSize,
                                    bold: true,
                                    color: m.nameColor,
                                    height: 1.5,
                                    font: m.font),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (m.address.isNotEmpty)
                    Text(
                      m.address,
                      style: TextStyle(
                        color: m.nameColor,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                      ),
                    ),
                  if (m.editor.trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          m.editor,
                          style: nast(11,
                              bold: true,
                              color: m.nameColor,
                              height: 1.6,
                              font: m.font),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            flex: 7,
            child: Column(
              children: [
                Container(
                  height: 24,
                  margin: const EdgeInsets.fromLTRB(0, 4, 4, 2),
                  decoration: BoxDecoration(
                    border: Border.all(width: 1, color: lc),
                  ),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        m.verse,
                        style: nast(12, bold: true, height: 1.6, font: m.font),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Container(
                    width: double.infinity,
                    margin: const EdgeInsets.fromLTRB(0, 2, 4, 2),
                    color: const Color(0xFFC62828),
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(
                            m.banner,
                            style: nast(40,
                                bold: true,
                                color: Colors.white,
                                height: 1.5,
                                font: m.font),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Container(
                  height: 24,
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(0, 2, 4, 4),
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(width: 1, color: lc),
                      bottom: BorderSide(width: 1, color: lc),
                    ),
                  ),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        info,
                        style: nast(12, bold: true, height: 1.6, font: m.font),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _realMast(Mast m) {
    final plain = m.style == 2;
    final band = m.style == 3;
    final textC = plain ? m.color : m.nameColor;
    final earC = band ? m.nameColor : Colors.black;
    final nameBox = Container(
      margin: const EdgeInsets.symmetric(vertical: 5, horizontal: 2),
      color: (plain || band) ? null : m.color,
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_hasLogo(m) && m.logoSide == 0) ...[
                  _logoW(m)!,
                  const SizedBox(width: 14),
                ],
                Text(
                  m.name,
                  style: nast(m.nameSize,
                      bold: true,
                      color: textC,
                      height: 1.5,
                      font: m.font),
                ),
                if (_hasLogo(m) && m.logoSide == 1) ...[
                  const SizedBox(width: 14),
                  _logoW(m)!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
    final infoBits = <String>[
      if (m.city.isNotEmpty) m.city,
      if (m.address.isNotEmpty) m.address,
      if (m.phone.isNotEmpty) m.phone,
      if (m.editor.trim().isNotEmpty) m.editor,
    ];
    return SizedBox(
      height: m.height,
      child: Column(
        children: [
          Expanded(
            child: Container(
              color: band ? m.color : null,
              child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: _ear([m.issue, m.price, m.weather],
                      c: earC, border: m.style == 1),
                ),
                Expanded(flex: 6, child: nameBox),
                Expanded(
                  flex: 2,
                  child: _ear([m.day, m.date, m.hijri],
                      leftSide: true, c: earC, border: m.style == 1),
                ),
              ],
            ),
            ),
          ),
          Container(
            height: 24,
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(width: 1, color: paper.lineColor),
                bottom: BorderSide(width: 0.6, color: paper.lineColor),
              ),
            ),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  infoBits.join('   ●   '),
                  style: nast(12, bold: true, height: 1.5, font: m.font),
                ),
              ),
            ),
          ),
        ],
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
    return samplePhoto(b.span * 13 + b.headline.hashCode, icon: 60);
  }

  Widget _tableW(Block b) {
    final rows = b.tbl
        .split('\n')
        .where((l) => l.trim().isNotEmpty)
        .map((l) => l.split('|').map((c) => c.trim()).toList())
        .toList();
    if (rows.isEmpty) return const SizedBox.shrink();
    final n = rows.map((r) => r.length).reduce(math.max);
    final tc = _tcFor(b);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
      child: ClipRect(
        child: SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          child: Table(
            border: TableBorder.all(
              color: b.borderColor,
              width: b.borderW.clamp(0.5, 3.0).toDouble(),
            ),
            children: [
              for (var r = 0; r < rows.length; r++)
                TableRow(
                  decoration: r == 0 ? BoxDecoration(color: b.color) : null,
                  children: [
                    for (var i = 0; i < n; i++)
                      Padding(
                        padding: const EdgeInsets.all(3),
                        child: Text(
                          i < rows[r].length ? rows[r][i] : '',
                          textAlign: TextAlign.center,
                          style: nast(
                            b.bodySize,
                            bold: r == 0 || b.bodyBold,
                            color: r == 0 ? Colors.white : tc,
                            height: 1.6,
                            font: b.bf,
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _content(Block b) {
    if (b.fill) return _fillImage(b);
    if (b.shape > 0) {
      return CustomPaint(
        painter: _ShapePainter(b.shape, b.color, b.borderColor, b.borderW, b.dark),
        child: const SizedBox.expand(),
      );
    }
    final tc = _tcFor(b);
    final hc = b.dark ? (b.headColor ?? Colors.white) : (b.headColor ?? tc);

    final kids = <Widget>[];
    if (b.tag.isNotEmpty) {
      kids.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 4, 2),
          child: Align(
            alignment: Alignment.centerRight,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 1),
              decoration: BoxDecoration(
                color: const Color(0xFFD32F2F),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                b.tag,
                style: nast(12, bold: true, color: Colors.white, height: 1.5),
              ),
            ),
          ),
        ),
      );
    }
    if (b.headline.isNotEmpty) {
      kids.add(
        Container(
          width: double.infinity,
          color: b.dark ? b.color : null,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            b.headline,
            textAlign: headAlignOf(b.headAlign),
            style: nast(
              b.headSize,
              bold: b.headBold,
              color: hc,
              height: 1.5,
              font: b.hf,
            ).copyWith(letterSpacing: b.letterSp),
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
            textAlign: headAlignOf(b.headAlign),
            style: nast(b.bodySize + 3,
                bold: true, color: tc, height: 1.7, font: b.bf),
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
                  style: nast(15, bold: true, color: tc, height: 1.6, font: b.bf),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (b.tbl.isNotEmpty) kids.add(Expanded(child: _tableW(b)));
    if (b.photo) {
      kids.add(Expanded(flex: b.photoFlex < 1 ? 1 : b.photoFlex, child: _photo(b)));
    }
    if (b.body.isNotEmpty) kids.add(Expanded(flex: 4, child: _bodyCols(b)));

    Widget inner = ClipRect(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: kids,
      ),
    );
    if (b.boxed) {
      inner = Container(
        decoration: BoxDecoration(border: Border.all(width: b.borderW, color: b.borderColor)),
        padding: const EdgeInsets.all(4),
        child: inner,
      );
    }
    return inner;
  }

  Widget _photo(Block b) {
    Widget im;
    if (b.image != null) {
      im = Image.memory(
        b.image!,
        fit: b.imageFit == 1 ? BoxFit.contain : (b.imageFit == 2 ? BoxFit.fill : BoxFit.cover),
        alignment: Alignment(b.imageAlignX, b.imageAlignY),
        width: double.infinity, height: double.infinity, cacheWidth: 1200,
      );
      im = Transform.scale(
        scale: b.imageZoom.clamp(1.0, 5.0),
        child: Transform(alignment: Alignment.center,
          transform: Matrix4.identity()
            ..rotateZ(b.imageRotation * math.pi / 2)
            ..scale(b.imageFlipH ? -1.0 : 1.0, b.imageFlipV ? -1.0 : 1.0),
          child: im),
      );
    } else if (export) {
      im = const SizedBox.shrink();
    } else {
      im = samplePhoto(b.headline.hashCode + b.span * 7 + b.body.length);
    }
    if (b.extra.isNotEmpty) {
      im = Row(
        children: [
          Expanded(child: im),
          for (final e in b.extra)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(right: 3),
                child: Image.memory(
                  e,
                  fit: BoxFit.cover,
                  width: double.infinity,
                  height: double.infinity,
                  cacheWidth: 900,
                ),
              ),
            ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: ClipRect(child: im)),
        if (b.caption.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              b.caption,
              textAlign: TextAlign.center,
              style: nast(10.5,
                  color: _tcFor(b), height: 1.8, font: b.bf),
            ),
          ),
      ],
    );
  }

  Widget _bodyCols(Block b) {
    final n = b.bodyCols < 1 ? 1 : b.bodyCols;
    final parts = splitWords(b.body, n);
    final tc = _tcFor(b);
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
                      ? BorderSide(width: 0.6, color: tc)
                      : BorderSide.none,
                ),
              ),
              child: ClipRect(
                child: Text(
                  parts[i],
                  textAlign: bodyAlignOf(b.bodyAlign),
                  style: nast(
                    b.bodySize,
                    bold: b.bodyBold,
                    color: tc,
                    height: b.lineH,
                    font: b.bf,
                  ).copyWith(letterSpacing: b.letterSp, wordSpacing: b.wordSp),
                ),
              ),
            ),
          ),
      ],
    );
  }
}


class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0x552196F3)
      ..strokeWidth = 0.6;
    for (double x = 0; x <= size.width; x += 50) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (double y = 0; y <= size.height; y += 50) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

const List<String> kPageNoStyles = ['1 2 3', '۱ ۲ ۳', 'الف ب پ', 'I II III'];

String pageNoText(int n, int style) {
  switch (style) {
    case 1:
      const d = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
      return '$n'.split('').map((c) => d[int.parse(c)]).join();
    case 2:
      const l = ['الف', 'ب', 'پ', 'ت', 'ٹ', 'ث', 'ج', 'چ', 'ح', 'خ', 'د', 'ڈ', 'ذ', 'ر', 'ڑ', 'ز', 'ژ', 'س', 'ش', 'ص', 'ض', 'ط', 'ظ', 'ع', 'غ', 'ف', 'ق', 'ک', 'گ', 'ل', 'م', 'ن', 'و', 'ہ', 'ی', 'ے'];
      final k = (n - 1) % l.length;
      final r = (n - 1) ~/ l.length;
      return r == 0 ? l[k] : '${l[k]}${r + 1}';
    case 3:
      const v = [1000, 900, 500, 400, 100, 90, 50, 40, 10, 9, 5, 4, 1];
      const s = ['M', 'CM', 'D', 'CD', 'C', 'XC', 'L', 'XL', 'X', 'IX', 'V', 'IV', 'I'];
      var x = n;
      final b = StringBuffer();
      for (var i = 0; i < v.length; i++) {
        while (x >= v[i]) {
          b.write(s[i]);
          x -= v[i];
        }
      }
      return b.toString();
    default:
      return '$n';
  }
}


class _ShapePainter extends CustomPainter {
  _ShapePainter(this.kind, this.fill, this.line, this.w, this.filled);
  final int kind;
  final Color fill, line;
  final double w;
  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(w, w, size.width - 2 * w, size.height - 2 * w);
    final f = Paint()..color = fill;
    final s = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round;
    if (kind == 1) {
      if (filled) canvas.drawRect(r, f);
      canvas.drawRect(r, s);
    } else if (kind == 2) {
      if (filled) canvas.drawOval(r, f);
      canvas.drawOval(r, s);
    } else {
      final y = size.height / 2;
      final a = Offset(w, y);
      final b = Offset(size.width - w, y);
      canvas.drawLine(a, b, s);
      if (kind == 4) {
        final h = math.min(size.height / 2, 24.0);
        canvas.drawLine(a, Offset(a.dx + h, y - h / 1.5), s);
        canvas.drawLine(a, Offset(a.dx + h, y + h / 1.5), s);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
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
  late final TextEditingController day =
      TextEditingController(text: widget.mast.day);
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
  late final TextEditingController address =
      TextEditingController(text: widget.mast.address);
  late final TextEditingController phone =
      TextEditingController(text: widget.mast.phone);
  late final TextEditingController hijri =
      TextEditingController(text: widget.mast.hijri);
  late final TextEditingController weather =
      TextEditingController(text: widget.mast.weather);
  late final TextEditingController banner =
      TextEditingController(text: widget.mast.banner);
  late final TextEditingController verse =
      TextEditingController(text: widget.mast.verse);

  void touch() {
    widget.onChanged();
    setState(() {});
  }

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
                'اخبار کا نام اور ماسٹ ہیڈ',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ),
            TextButton(onPressed: widget.onClose, child: const Text('بند کریں')),
          ],
        ),
        chipsRow('ماسٹ ہیڈ کا انداز', [
          'سادہ',
          'خانوں کے ساتھ',
          'کلاسک (سادہ نام)',
          'رنگین پٹی',
          'اخباری (دائیں بڑا نام + سرخ بینر)'
        ], m.style, (i) {
          m.style = i;
          touch();
        }),
        colorRow('ماسٹ ہیڈ کا رنگ', m.color, (c) {
          m.color = c;
          touch();
        }),
        colorRow('اخبار کے نام کا رنگ', m.nameColor, (c) {
          m.nameColor = c;
          touch();
        }, colors: [Colors.white, ...kPalette]),
        sliderRow('ماسٹ ہیڈ کی اونچائی', m.height, 90, 300, (v) {
          m.height = v.roundToDouble();
          touch();
        }),
        sliderRow('اخبار کے نام کا سائز', m.nameSize, 30, 150, (v) {
          m.nameSize = v.roundToDouble();
          touch();
        }),
        sliderRow('شہر / ذیلی نام کا سائز', m.subSize, 10, 44, (v) {
          m.subSize = v.roundToDouble();
          touch();
        }),
        chipsRow('تیار لوگو (نشان)', ['کوئی نہیں', ...kEmblemNames],
            m.emblem + 1, (i) {
          m.emblem = i - 1;
          touch();
        }),
        if (m.emblem >= 0)
          colorRow('نشان کا رنگ', m.emblemColor, (c) {
            m.emblemColor = c;
            touch();
          }, colors: [Colors.white, ...kPalette]),
        sliderRow('لوگو کا سائز', m.logoSize, 30, 280, (v) {
          m.logoSize = v.roundToDouble();
          touch();
        }),
        chipsRow('لوگو کی جگہ', ['نام کے دائیں', 'نام کے بائیں'], m.logoSide,
            (i) {
          m.logoSide = i;
          touch();
        }),
        fontRow('ماسٹ ہیڈ کا فونٹ', m.font, (i) {
          m.font = i;
          touch();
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
        editField(day, 'دن', (v) {
          m.day = v;
          widget.onChanged();
        }),
        editField(date, 'تاریخ', (v) {
          m.date = v;
          widget.onChanged();
        }),
        editField(hijri, 'اسلامی تاریخ', (v) {
          m.hijri = v;
          widget.onChanged();
        }),
        editField(banner, 'سرخ بینر کی سرخی (اخباری انداز میں)', (v) {
          m.banner = v;
          widget.onChanged();
        }),
        editField(verse, 'آیت / ماٹو (اوپر کی پٹی)', (v) {
          m.verse = v;
          widget.onChanged();
        }),
        editField(weather, 'موسم (مثلاً: لاہور 24° صاف)', (v) {
          m.weather = v;
          widget.onChanged();
        }),
        editField(issue, 'جلد / شمارہ نمبر', (v) {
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
        editField(address, 'دفتر کا پتہ', (v) {
          m.address = v;
          widget.onChanged();
        }),
        editField(phone, 'رابطہ نمبر', (v) {
          m.phone = v;
          widget.onChanged();
        }),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () async {
                  final bytes = await pickImage(maxW: 800);
                  if (bytes != null) {
                    m.logo = bytes;
                    touch();
                  }
                },
                icon: const Icon(Icons.image),
                label: Text(m.logo == null ? 'لوگو چنیں' : 'لوگو بدلیں'),
              ),
            ),
            if (m.logo != null)
              IconButton(
                onPressed: () {
                  m.logo = null;
                  touch();
                },
                icon: const Icon(Icons.delete_outline),
              ),
          ],
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: () async {
            await saveMastTemplate(m);
            if (context.mounted) {
              toast(context, 'ماسٹ ہیڈ محفوظ ہو گیا، ہر نئے اخبار میں خود لگے گا');
            }
          },
          icon: const Icon(Icons.bookmark_added),
          label: const Text('اسے ہر نئے اخبار کے لیے محفوظ کریں'),
        ),
        const SizedBox(height: 20),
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
    required this.onDuplicate,
    required this.onMove,
    required this.onAddHere,
    required this.onBandMove,
    required this.onBandDelete,
    required this.onAddBand,
    this.onFocus,
    this.onExportNews,
    this.onCopyTo,
  });

  final Block block;
  final Band band;
  final int cols;
  final VoidCallback onChanged;
  final VoidCallback onClose;
  final VoidCallback onDelete;
  final VoidCallback onDuplicate;
  final void Function(int) onMove;
  final void Function(Block) onAddHere;
  final void Function(int) onBandMove;
  final VoidCallback onBandDelete;
  final void Function(Block) onAddBand;
  final VoidCallback? onFocus;
  final void Function(int)? onExportNews;
  final VoidCallback? onCopyTo;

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
  late final TextEditingController tblC =
      TextEditingController(text: widget.block.tbl);
  late final TextEditingController customSize =
      TextEditingController(text: widget.block.headSize.round().toString());

  int tab = 0;

  void touch() {
    widget.onChanged();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.block;
    const sizes = [12, 14, 16, 18, 20, 24, 28, 32, 36, 48];
    const tabNames = ['مواد', 'فونٹ', 'سائز و جگہ', 'رنگ و بارڈر', 'تصویر', 'عمل'];
    const tabIcons = [
      Icons.edit_note,
      Icons.text_fields,
      Icons.open_with,
      Icons.palette,
      Icons.image,
      Icons.tune,
    ];
    final groups = <List<Widget>>[
      b.fill
          ? <Widget>[]
          : <Widget>[
          if (b.shape > 0) ...[
            chipsRow('شکل کی قسم', ['چوکور', 'دائرہ', 'لکیر', 'تیر'], b.shape - 1,
                (i) {
              b.shape = i + 1;
              touch();
            }),
            SwitchListTile(
              dense: true,
              title: const Text('شکل رنگ سے بھری ہوئی'),
              value: b.dark,
              onChanged: (v) {
                b.dark = v;
                touch();
              },
            ),
            colorRow('بھرنے کا رنگ', b.color, (c) {
              b.color = c;
              touch();
            }),
            colorRow('کنارے کا رنگ', b.borderColor, (c) {
              b.borderColor = c;
              touch();
            }),
            sliderRow('کنارے کی موٹائی', b.borderW, 0.5, 12, (v) {
              b.borderW = v;
              touch();
            }),
          ],
          if (b.tbl.isNotEmpty) ...[
            const Text('جدول: ہر لائن ایک قطار ہے، خانوں کو | سے الگ کریں۔ پہلی قطار عنوان ہے۔'),
            const SizedBox(height: 6),
            editField(tblC, 'جدول کا متن', (v) {
              b.tbl = v.trim().isEmpty ? ' ' : v;
              widget.onChanged();
            }, lines: 7),
            colorRow('عنوان قطار کا رنگ', b.color, (c) {
              b.color = c;
              touch();
            }),
            colorRow('لکیروں کا رنگ', b.borderColor, (c) {
              b.borderColor = c;
              touch();
            }),
          ],
          chipsRow(
              'ٹیگ (سرخی کے اوپر سرخ پٹی)',
              ['کوئی نہیں', 'بریکنگ نیوز', 'خصوصی رپورٹ', 'ایکسکلوزو', 'تازہ ترین', 'اہم خبر'],
              const ['', 'بریکنگ نیوز', 'خصوصی رپورٹ', 'ایکسکلوزو', 'تازہ ترین', 'اہم خبر']
                  .indexOf(b.tag)
                  .clamp(0, 5)
                  .toInt(), (i) {
            b.tag = const ['', 'بریکنگ نیوز', 'خصوصی رپورٹ', 'ایکسکلوزو', 'تازہ ترین', 'اہم خبر'][i];
            touch();
          }),
          OutlinedButton.icon(
            onPressed: () {
              final r = math.Random();
              b.headline = kSampleHeads[r.nextInt(kSampleHeads.length)];
              b.body = kSampleBodies[r.nextInt(kSampleBodies.length)];
              head.text = b.headline;
              body.text = b.body;
              touch();
            },
            icon: const Icon(Icons.auto_fix_high),
            label: const Text('نمونہ سرخی اور خبر ڈالیں'),
          ),
          const SizedBox(height: 8),
          editField(head, 'سرخی', (v) {
            b.headline = v;
            widget.onChanged();
          }, onTap: widget.onFocus),
          editField(sub, 'ذیلی سرخی / تعارف', (v) {
            b.subhead = v;
            widget.onChanged();
          }, onTap: widget.onFocus),
          editField(by, 'رپورٹر / کالم نگار / مصنف کا نام', (v) {
            b.byline = v;
            widget.onChanged();
          }, onTap: widget.onFocus),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final bytes = await pickImage(maxW: 600);
                    if (bytes != null) {
                      b.authorImage = bytes;
                      touch();
                    }
                  },
                  icon: const Icon(Icons.person),
                  label: Text(b.authorImage == null
                      ? 'کالم نگار کی تصویر'
                      : 'تصویر بدلیں'),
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
          }, lines: 6, onTap: widget.onFocus),
          ],
      b.fill
          ? <Widget>[]
          : <Widget>[
          Row(
            children: [
              const Text('سرخی کا سائز:'),
              IconButton(
                onPressed: () {
                  b.headSize = math.max(8, b.headSize - 2);
                  customSize.text = '${b.headSize.round()}';
                  touch();
                },
                icon: const Icon(Icons.remove_circle, color: kGreen),
              ),
              Text('${b.headSize.round()}',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold)),
              IconButton(
                onPressed: () {
                  b.headSize = math.min(150, b.headSize + 2);
                  customSize.text = '${b.headSize.round()}';
                  touch();
                },
                icon: const Icon(Icons.add_circle, color: kGreen),
              ),
              const SizedBox(width: 10),
              const Text('متن:'),
              IconButton(
                onPressed: () {
                  b.bodySize = math.max(8, b.bodySize - 1);
                  touch();
                },
                icon: const Icon(Icons.remove_circle, color: kGreen),
              ),
              Text('${b.bodySize.round()}',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold)),
              IconButton(
                onPressed: () {
                  b.bodySize = math.min(40, b.bodySize + 1);
                  touch();
                },
                icon: const Icon(Icons.add_circle, color: kGreen),
              ),
            ],
          ),
          const Text('سرخی کا سائز:'),
          Wrap(
            spacing: 6,
            runSpacing: 2,
            children: [
              for (final s in sizes)
                ChoiceChip(
                  label: Text('$s'),
                  selected: b.headSize.round() == s,
                  onSelected: (_) {
                    b.headSize = s.toDouble();
                    customSize.text = '$s';
                    touch();
                  },
                ),
            ],
          ),
          const SizedBox(height: 6),
          editField(customSize, 'اپنا سائز لکھیں (8 سے 150)', (v) {
            final d = double.tryParse(v);
            if (d != null && d >= 8 && d <= 150) {
              b.headSize = d;
              touch();
            }
          }, type: TextInputType.number),
          Wrap(
            spacing: 8,
            children: [
              FilterChip(
                label: const Text('سرخی بولڈ'),
                selected: b.headBold,
                onSelected: (v) {
                  b.headBold = v;
                  touch();
                },
              ),
              FilterChip(
                label: const Text('متن بولڈ'),
                selected: b.bodyBold,
                onSelected: (v) {
                  b.bodyBold = v;
                  touch();
                },
              ),
            ],
          ),
          chipsRow('سرخی کی سمت', ['دائیں', 'درمیان', 'بائیں'], b.headAlign,
              (i) {
            b.headAlign = i;
            touch();
          }),
          chipsRow('متن کی سمت', ['برابر', 'دائیں', 'درمیان', 'بائیں'],
              b.bodyAlign, (i) {
            b.bodyAlign = i;
            touch();
          }),
          sliderRow('متن کا سائز', b.bodySize, 8, 26, (v) {
            b.bodySize = v;
            touch();
          }),
          sliderRow('لائنوں کا فاصلہ (x10)', b.lineH * 10, 12, 30, (v) {
            b.lineH = v / 10;
            touch();
          }),
          sliderRow('حروف کا فاصلہ', b.letterSp, -2, 6, (v) {
            b.letterSp = double.parse(v.toStringAsFixed(1));
            touch();
          }),
          sliderRow('الفاظ کا فاصلہ', b.wordSp, -4, 20, (v) {
            b.wordSp = double.parse(v.toStringAsFixed(1));
            touch();
          }),
          sliderRow('متن کے کالم', b.bodyCols.toDouble(), 1, 5, (v) {
            b.bodyCols = v.round();
            touch();
          }),
          fontRow('سرخی کا فونٹ', b.headFont, (i) {
            b.headFont = i;
            touch();
          }, allowDefault: true),
          fontRow('متن کا فونٹ', b.bodyFont, (i) {
            b.bodyFont = i;
            touch();
          }, allowDefault: true),
          colorRow('سرخی کا رنگ', b.headColor, (c) {
            b.headColor = c;
            touch();
          }, onAuto: () {
            b.headColor = null;
            touch();
          }),
          colorRow('لکھائی کا رنگ', b.textColor, (c) {
            b.textColor = c;
            touch();
          }, onAuto: () {
            b.textColor = null;
            touch();
          }),
                  ],
      <Widget>[
        Row(
          children: [
            const Text('چوڑائی:'),
            IconButton(
              onPressed: () {
                b.wscale = math.max(0.3, b.wscale - 0.1);
                touch();
              },
              icon: const Icon(Icons.remove_circle_outline),
            ),
            IconButton(
              onPressed: () {
                b.wscale = math.min(4.0, b.wscale + 0.1);
                touch();
              },
              icon: const Icon(Icons.add_circle_outline),
            ),
            TextButton(
              onPressed: () {
                normalizeBand(widget.band, widget.cols);
                touch();
              },
              child: const Text('برابر کریں'),
            ),
          ],
        ),
        sliderRow('چوڑائی (باریک)', b.wscale * 10, 3, 40, (v) {
          b.wscale = v / 10;
          touch();
        }),
        sliderRow('خبر کتنے کالموں میں', b.span.toDouble(), 1,
            widget.cols.toDouble(), (v) {
          b.span = v.round();
          touch();
        }),
        Row(
          children: [
            const Text('اونچائی:'),
            IconButton(
              onPressed: () {
                widget.band.flex = math.max(1, widget.band.flex - 1);
                touch();
              },
              icon: const Icon(Icons.remove_circle_outline),
            ),
            IconButton(
              onPressed: () {
                widget.band.flex = math.min(100, widget.band.flex + 1);
                touch();
              },
              icon: const Icon(Icons.add_circle_outline),
            ),
          ],
        ),
        sliderRow('پٹی کی اونچائی', widget.band.flex.toDouble(), 1, 100, (v) {
          widget.band.flex = v.round();
          touch();
        }),
      ],
      b.fill
          ? <Widget>[]
          : <Widget>[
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
          colorRow('خانے کا پس منظر', b.bg, (c) {
            b.bg = c;
            touch();
          }, colors: kBgPalette),
          colorRow('اس پٹی کے سب خانوں کا پس منظر', null, (c) {
            for (final x in widget.band.blocks) {
              x.bg = c;
            }
            touch();
          }, colors: kBgPalette),
          SwitchListTile(
            dense: true,
            title: const Text('چوکور خانہ (بارڈر)'),
            value: b.boxed,
            onChanged: (v) {
              b.boxed = v;
              touch();
            },
          ),
          if (b.boxed) ...[
            colorRow('بارڈر کا رنگ', b.borderColor, (c) {
              b.borderColor = c;
              touch();
            }),
            sliderRow('بارڈر کی موٹائی', b.borderW, 0.5, 10, (v) {
              b.borderW = double.parse(v.toStringAsFixed(1));
              touch();
            }),
          ],
                  ],
      <Widget>[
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
            editField(cap, 'تصویر کا کیپشن', (v) {
              b.caption = v;
              widget.onChanged();
            }),
          if (!b.fill)
            sliderRow('تصویر کا حصہ (بڑا = تصویر بڑی)', b.photoFlex.toDouble(),
                1, 10, (v) {
              b.photoFlex = v.round();
              touch();
            }),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var k = 0; k < b.extra.length; k++)
                Stack(
                  children: [
                    Image.memory(b.extra[k],
                        width: 64, height: 64, fit: BoxFit.cover, cacheWidth: 200),
                    Positioned(
                      top: 0,
                      left: 0,
                      child: GestureDetector(
                        onTap: () {
                          b.extra.removeAt(k);
                          touch();
                        },
                        child: const CircleAvatar(
                          radius: 11,
                          backgroundColor: Colors.red,
                          child: Icon(Icons.close, size: 14, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              if (!b.fill)
                OutlinedButton.icon(
                  onPressed: () async {
                    final bytes = await pickImage();
                    if (bytes != null) {
                      b.extra.add(bytes);
                      touch();
                    }
                  },
                  icon: const Icon(Icons.add_photo_alternate),
                  label: const Text('مزید تصویر شامل کریں'),
                ),
            ],
          ),
          Row(children: [
            Expanded(child: OutlinedButton.icon(
              onPressed: () async {
                final bytes = await pickImage();
                if (bytes != null) { b.image = bytes; b.imageZoom = 1; b.imageAlignX = 0; b.imageAlignY = 0; b.imageRotation = 0; b.imageFlipH = false; b.imageFlipV = false; touch(); }
              },
              icon: const Icon(Icons.image),
              label: Text(b.image == null ? 'تصویر چنیں' : 'تصویر بدلیں'),
            )),
            if (b.image != null) IconButton(tooltip: 'تصویر ہٹائیں', onPressed: () { b.image = null; touch(); }, icon: const Icon(Icons.delete_outline)),
          ]),
          if (b.image != null) ...[
            const Divider(),
            const Text('تصویر کی زوم اور پوزیشن', style: TextStyle(fontWeight: FontWeight.bold)),
            sliderRow('زوم اِن / آؤٹ', b.imageZoom, 1, 5, (v) { b.imageZoom = v; touch(); }),
            sliderRow('دائیں / بائیں فوکس', b.imageAlignX, -1, 1, (v) { b.imageAlignX = v; touch(); }),
            sliderRow('اوپر / نیچے فوکس', b.imageAlignY, -1, 1, (v) { b.imageAlignY = v; touch(); }),
            Wrap(spacing: 6, runSpacing: 4, children: [
              OutlinedButton.icon(onPressed: () { b.imageRotation = (b.imageRotation + 1) % 4; touch(); }, icon: const Icon(Icons.rotate_right), label: const Text('90° گھمائیں')),
              OutlinedButton.icon(onPressed: () { b.imageFlipH = !b.imageFlipH; touch(); }, icon: const Icon(Icons.flip), label: const Text('دائیں بائیں پلٹیں')),
              OutlinedButton.icon(onPressed: () { b.imageFlipV = !b.imageFlipV; touch(); }, icon: const Icon(Icons.flip_camera_android), label: const Text('اوپر نیچے پلٹیں')),
              OutlinedButton.icon(onPressed: () { b.imageZoom = 1; b.imageAlignX = 0; b.imageAlignY = 0; b.imageRotation = 0; b.imageFlipH = false; b.imageFlipV = false; b.imageFit = 0; touch(); }, icon: const Icon(Icons.restart_alt), label: const Text('اصل حالت')),
            ]),
            const SizedBox(height: 6),
            chipsRow('تصویر فریم میں دکھائیں', ['کراپ بھر کر', 'مکمل تصویر', 'پورا خانہ'], b.imageFit, (i) { b.imageFit = i; touch(); }),
            OutlinedButton.icon(
              onPressed: () async {
                final cropped = await cropPhotoBytes(context, b.image!);
                if (cropped != null) { b.image = cropped; b.imageZoom = 1; b.imageAlignX = 0; b.imageAlignY = 0; touch(); }
              },
              icon: const Icon(Icons.crop), label: const Text('منتخب حصہ کراپ کریں'),
            ),
          ],
        ],
      ],
      <Widget>[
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
              onPressed: widget.onDuplicate,
              child: const Text('اس حصے کی نقل'),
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
              onPressed: () => widget.onAddBand(newStory(widget.cols, cols: 3)),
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
            if (widget.onCopyTo != null)
              OutlinedButton.icon(
                onPressed: widget.onCopyTo,
                icon: const Icon(Icons.copy_all),
                label: const Text('دوسرے صفحے پر نقل بھیجیں'),
              ),
            if (widget.onExportNews != null) ...[
              FilledButton.icon(
                onPressed: () => widget.onExportNews!(0),
                icon: const Icon(Icons.image),
                label: const Text('اس خبر کی JPG'),
              ),
              FilledButton.icon(
                onPressed: () => widget.onExportNews!(1),
                icon: const Icon(Icons.picture_as_pdf),
                label: const Text('اس خبر کی PDF'),
              ),
            ],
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
    ];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
          child: Row(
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
        ),
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            children: [
              for (var t = 0; t < tabNames.length; t++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: ChoiceChip(
                    avatar: Icon(tabIcons[t],
                        size: 18,
                        color: tab == t ? Colors.white : Colors.black54),
                    label: Text(tabNames[t]),
                    labelStyle: TextStyle(
                      color: tab == t ? Colors.white : Colors.black87,
                      fontWeight: FontWeight.bold,
                    ),
                    selectedColor: kGreen,
                    selected: tab == t,
                    onSelected: (_) => setState(() => tab = t),
                  ),
                ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: groups[tab].isEmpty
                ? [
                    const Padding(
                      padding: EdgeInsets.all(20),
                      child: Text(
                        'اس قسم کے لیے اس حصے میں کوئی ترتیب نہیں۔',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ]
                : groups[tab],
          ),
        ),
      ],
    );
  }
}

// ===========================================================================
//  اسکرینیں: ہوم، اخبارات کی فہرست، پیش منظر، تصاویر
// ===========================================================================

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Map<String, dynamic>> recent = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final l = await listProjects();
      if (mounted) setState(() => recent = l);
    } catch (_) {}
  }

  void _go(Widget Function() page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page()))
        .then((_) => _load());
  }

  Widget _tile(IconData icon, String title, String sub, Widget Function() page,
      {bool main = false}) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(19),
          child: InkWell(
            borderRadius: BorderRadius.circular(19),
            onTap: () => _go(page),
            child: Ink(
              height: 124,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: main
                      ? const [Color(0xFF8050A8), Color(0xFF43205F)]
                      : const [Color(0xFF573477), Color(0xFF30204C)],
                ),
                borderRadius: BorderRadius.circular(19),
                border: Border.all(
                    color: main ? const Color(0xFFFFD76A) : Colors.white24,
                    width: main ? 1.7 : 1),
                boxShadow: const [
                  BoxShadow(color: Color(0x26000000), blurRadius: 9,
                      offset: Offset(0, 4)),
                ],
              ),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 9),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: main ? const Color(0x33FFD76A) : Colors.white12,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, size: 27,
                        color: main ? const Color(0xFFFFD76A) : Colors.white),
                  ),
                  const SizedBox(height: 7),
                  Text(title,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 1),
                  Text(sub,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Color(0xFFD9CDE5), fontSize: 11)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _quick(IconData icon, String label, VoidCallback f) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Material(
          color: const Color(0x22FFFFFF),
          borderRadius: BorderRadius.circular(15),
          child: InkWell(
            borderRadius: BorderRadius.circular(15),
            onTap: f,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 2),
              child: Column(
                children: [
                  Icon(icon, color: const Color(0xFFFFD76A), size: 25),
                  const SizedBox(height: 5),
                  Text(label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: const TextStyle(
                          color: Colors.white, fontSize: 11.5,
                          fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _section(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 6),
        child: Text(t,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold)),
      );

  Widget _navItem(IconData ic, String label, VoidCallback f, {bool on = false}) {
    return Expanded(
      child: InkWell(
        onTap: f,
        child: Container(
          margin: const EdgeInsets.all(4),
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: on ? Colors.amber : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(ic, color: on ? Colors.black87 : Colors.white70),
              Text(label,
                  style: TextStyle(
                      fontSize: 12,
                      color: on ? Colors.black87 : Colors.white70)),
            ],
          ),
        ),
      ),
    );
  }

  void _help() {
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('مدد'),
        content: const Text(
            '۱۔ "نیا پروجیکٹ" سے اخبار شروع کریں۔\n۲۔ کسی خبر یا تصویر پر ٹیپ کریں، نیچے ٹیبز میں فونٹ، سائز، رنگ اور تصویر کے سب آپشن ملیں گے۔\n۳۔ دو انگلیوں سے صفحہ بڑا چھوٹا کریں۔\n۴۔ اوپر سے PDF بنائیں یا شیئر کریں۔'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('ٹھیک ہے')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: CustomPaint(painter: _HomeBg())),
          SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.only(bottom: 12),
                    children: [
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: Image.asset(
                                'assets/icon.png',
                                fit: BoxFit.cover,
                                errorBuilder: (c, e, s) => const Icon(
                                    Icons.newspaper,
                                    color: Colors.white,
                                    size: 40),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('RAHGEER',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 26,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 2)),
                              Text('PDF Creator',
                                  style: TextStyle(
                                      color: Colors.amber,
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Center(
                        child: Text(
                          'اخبار، رسالہ، کتاب اور بروشر بنانے کا مکمل حل',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white70, fontSize: 14),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 15, vertical: 13),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF68418B), Color(0xFF392052)],
                              begin: Alignment.topRight,
                              end: Alignment.bottomLeft,
                            ),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.auto_awesome,
                                  color: Color(0xFFFFD76A), size: 29),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('آج کی اشاعت شروع کریں',
                                        style: TextStyle(color: Colors.white,
                                            fontSize: 15,
                                            fontWeight: FontWeight.bold)),
                                    Text('نیا شمارہ بنائیں یا محفوظ کام جاری رکھیں',
                                        style: TextStyle(color: Colors.white70,
                                            fontSize: 11.5)),
                                  ],
                                ),
                              ),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFFFFD76A),
                                  foregroundColor: const Color(0xFF342044),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 10),
                                ),
                                onPressed: () =>
                                    _go(() => const ProjectsScreen(autoNew: true)),
                                child: const Text('شروع کریں',
                                    style: TextStyle(fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 7),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        child: Column(
                          children: [
                            Row(children: [
                              _tile(Icons.add_box, 'نیا پروجیکٹ',
                                  'اخبار بنائیں',
                                  () => const ProjectsScreen(autoNew: true),
                                  main: true),
                              _tile(Icons.folder, 'پروجیکٹس', 'محفوظ فائلیں',
                                  () => const ProjectsScreen()),
                              _tile(Icons.dashboard_customize, 'ٹیمپلیٹس',
                                  'تیار اخبار',
                                  () => const LibraryScreen()),
                            ]),
                            Row(children: [
                              _tile(Icons.menu_book, 'کتاب', 'تیار کریں',
                                  () => const BookScreen()),
                              _tile(Icons.auto_stories, 'رسالہ / میگزین',
                                  'ماہنامہ ڈیزائن',
                                  () => const ProjectsScreen(autoNew: true)),
                              _tile(Icons.campaign, 'بروشر / اشتہارات',
                                  'پوسٹر بنائیں', () => const PosterScreen()),
                            ]),
                          ],
                        ),
                      ),
                      _section('حالیہ پروجیکٹس'),
                      SizedBox(
                        height: 58,
                        child: recent.isEmpty
                            ? const Center(
                                child: Text('ابھی کوئی پروجیکٹ محفوظ نہیں',
                                    style: TextStyle(color: Colors.white60)))
                            : ListView(
                                scrollDirection: Axis.horizontal,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 14),
                                children: [
                                  for (final p in recent.take(8))
                                    Padding(
                                      padding: const EdgeInsets.all(4),
                                      child: ActionChip(
                                        avatar: const Icon(Icons.newspaper,
                                            size: 18),
                                        label: Text(
                                            '${p['title'] ?? p['name'] ?? 'اخبار'}'),
                                        onPressed: () =>
                                            _go(() => const ProjectsScreen()),
                                      ),
                                    ),
                                ],
                              ),
                      ),
                      _section('فوری اوزار'),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Row(
                          children: [
                            _quick(Icons.picture_as_pdf, 'PDF بنائیں',
                                () => _go(() => const ProjectsScreen())),
                            _quick(Icons.image, 'تصاویر',
                                () => _go(() => const ProjectsScreen())),
                            _quick(Icons.font_download, 'فونٹس', () async {
                              showModalBottomSheet(
                                context: context,
                                builder: (c) => ListView(
                                  children: [
                                    ListTile(
                                      leading: const Icon(Icons.add_circle,
                                          color: kGreen),
                                      title: const Text(
                                          'اپنا فونٹ شامل کریں (TTF / OTF فائل)'),
                                      onTap: () async {
                                        await addCustomFont(c);
                                        if (c.mounted) Navigator.pop(c);
                                      },
                                    ),
                                    for (var i = 0; i < kFontNames.length; i++)
                                      ListTile(
                                        title: Text(
                                            'راہگیر اخبار — ${kFontNames[i]}',
                                            style: fontStyle(i, 20,
                                                FontWeight.normal,
                                                Colors.black87, 1.8)),
                                      ),
                                  ],
                                ),
                              );
                            }),
                            _quick(Icons.crop_portrait, 'صفحہ سیٹ اپ',
                                () => _go(() => const ProjectsScreen(autoNew: true))),
                            _quick(Icons.search, 'پروجیکٹ تلاش',
                                () => _go(() => const ProjectsScreen())),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Center(
                        child: Text(
                          kBuild > 0 ? 'نسخہ $kBuild' : 'راہگیر',
                          style: const TextStyle(
                              color: Colors.white54, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  color: const Color(0xFF2A1240),
                  child: Row(
                    children: [
                      _navItem(Icons.home, 'ہوم', () {}, on: true),
                      _navItem(Icons.layers, 'پروجیکٹس',
                          () => _go(() => const ProjectsScreen())),
                      _navItem(Icons.folder_open, 'لائبریری',
                          () => _go(() => const LibraryScreen())),
                      _navItem(Icons.help_outline, 'مدد', _help),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeBg extends CustomPainter {
  const _HomeBg();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1B0B33), Color(0xFF3A1A5E), Color(0xFF241046)],
        ).createShader(rect),
    );
    final line = Paint()
      ..color = const Color(0x14FFFFFF)
      ..strokeWidth = 1;
    for (double x = 20; x < size.width; x += 46) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), line);
    }
    final dash = Paint()
      ..color = const Color(0x0DFFFFFF)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    for (double y = 40; y < size.height; y += 26) {
      for (double x = 24; x < size.width - 40; x += 46) {
        final w = 14 + ((x * 7 + y * 3) % 22);
        canvas.drawLine(Offset(x, y), Offset(x + w, y), dash);
      }
    }
    final c = Offset(size.width * 0.85, size.height * 0.12);
    canvas.drawCircle(
      c,
      size.width * 0.7,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x33FFD54F), Color(0x00FFD54F)],
        ).createShader(Rect.fromCircle(center: c, radius: size.width * 0.7)),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({super.key, this.autoNew = false});

  final bool autoNew;

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  List<Map<String, dynamic>> items = [];
  bool loading = true;
  String query = '';

  @override
  void initState() {
    super.initState();
    _load();
    if (widget.autoNew) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _new();
      });
    }
  }

  Future<void> _load() async {
    final l = await listProjects();
    if (!mounted) return;
    setState(() {
      items = l;
      loading = false;
    });
  }

  Future<void> _open(Paper p) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => NewspaperScreen(paper: p)),
    );
    _load();
  }

  Future<void> _new() async {
    final c = TextEditingController(text: 'میرا اخبار');
    var design = -1;
    var edition = -1;
    final title = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('نیا اخبار / میگزین'),
        content: StatefulBuilder(
          builder: (ctx, setS) => SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: c,
                  textDirection: TextDirection.rtl,
                  decoration: const InputDecoration(
                    labelText: 'نام (فائل کا نام)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                const Text('مکمل شمارہ نمونہ (اختیاری):'),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final k = await pickEditionVisual(ctx);
                          if (k != null) setS(() => edition = k);
                        },
                        icon: const Icon(Icons.grid_view),
                        label: Text(edition < 0
                            ? 'تیار اخبار چنیں (تصویر دیکھ کر)'
                            : '${edition + 1}۔ ${shortEditionName(edition)}'),
                      ),
                    ),
                    if (edition >= 0)
                      IconButton(
                        tooltip: 'ہٹائیں',
                        onPressed: () => setS(() => edition = -1),
                        icon: const Icon(Icons.close),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text('رنگوں کا ڈیزائن چنیں:'),
                Wrap(
                  spacing: 6,
                  children: [
                    ChoiceChip(
                      label: const Text('میرا محفوظ ماسٹ ہیڈ'),
                      selected: design == -1,
                      onSelected: (_) => setS(() => design = -1),
                    ),
                    for (var i = 0; i < kDesigns.length; i++)
                      ChoiceChip(
                        avatar: CircleAvatar(backgroundColor: kDesigns[i].color),
                        label: Text(kDesigns[i].name),
                        selected: design == i,
                        onSelected: (_) => setS(() => design = i),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('منسوخ'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, c.text.trim()),
            child: const Text('بنائیں'),
          ),
        ],
      ),
    );
    if (title == null) return;
    final mast = await loadMastTemplate();
    final p = makePaper(title.isEmpty ? 'میرا اخبار' : title, mast);
    if (edition >= 0) {
      applyEdition(p, edition);
      if (edition >= 3) {
        await ensureFonts(p);
        fixOverflow(p);
      }
    } else if (design >= 0) {
      applyDesign(p, kDesigns[design]);
      if (kDesigns[design].mag) makeMagazine(p);
      applyDesign(p, kDesigns[design]);
    }
    await saveProject(p);
    if (!mounted) return;
    await _open(p);
  }

  Future<void> _openId(String id) async {
    final p = await loadProject(id);
    if (!mounted) return;
    if (p == null) {
      toast(context, 'یہ اخبار کھل نہیں سکا');
      return;
    }
    await _open(p);
  }

  Future<void> _dup(String id) async {
    final p = await duplicateProject(id);
    if (!mounted) return;
    toast(context, p == null ? 'نقل نہیں بن سکی' : 'اخبار کی نقل بن گئی');
    _load();
  }

  Future<void> _del(String id, String title) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('اخبار حذف کریں؟'),
        content: Text('"$title" ہمیشہ کے لیے مٹ جائے گا۔'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('نہیں'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف کریں'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await deleteProject(id);
    _load();
  }

  String _when(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${d.day}-${d.month}-${d.year}  ${d.hour}:${d.minute.toString().padLeft(2, '0')}';
  }

  Widget _projectStat(String label, int value, IconData icon) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: kGreen, size: 20),
          const SizedBox(height: 3),
          Text('$value',
              style: const TextStyle(
                  color: kDarkGreen, fontSize: 18,
                  fontWeight: FontWeight.bold)),
          Text(label,
              style: const TextStyle(color: Colors.black54, fontSize: 11)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = items.where((it) {
      final title = (it['title'] ?? 'اخبار').toString().toLowerCase();
      return title.contains(query.trim().toLowerCase());
    }).toList();
    final totalPages = items.fold<int>(0, (sum, it) =>
        sum + (it['pages'] is num ? (it['pages'] as num).toInt() : 1));
    final totalNews = items.fold<int>(0, (sum, it) =>
        sum + (it['news'] is num ? (it['news'] as num).toInt() : 0));
    return Scaffold(
      appBar: AppBar(
        title: const Text('میرے اخبارات'),
        actions: [
          IconButton(
            tooltip: 'تلاش صاف کریں',
            icon: const Icon(Icons.filter_alt_off),
            onPressed: query.isEmpty ? null : () => setState(() => query = ''),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _new,
        icon: const Icon(Icons.add),
        label: const Text('نیا اخبار'),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                  child: TextField(
                    textDirection: TextDirection.rtl,
                    onChanged: (v) => setState(() => query = v),
                    decoration: InputDecoration(
                      hintText: 'اخبار یا پروجیکٹ کا نام تلاش کریں',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: query.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close),
                              onPressed: () => setState(() => query = ''),
                            ),
                    ),
                  ),
                ),
                if (items.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 11),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEAF3E9),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFD4E5D2)),
                      ),
                      child: Row(
                        children: [
                          _projectStat('اخبارات', items.length, Icons.newspaper),
                          _projectStat('صفحات', totalPages, Icons.description),
                          _projectStat('خبریں', totalNews, Icons.article_outlined),
                        ],
                      ),
                    ),
                  ),
                Expanded(
                  child: items.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'ابھی کوئی اخبار محفوظ نہیں۔\nنیچے "نیا اخبار" دبائیں۔',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 18),
                            ),
                          ),
                        )
                      : visible.isEmpty
                          ? const Center(
                              child: Text('اس نام کا کوئی پروجیکٹ نہیں ملا۔',
                                  style: TextStyle(fontSize: 16)),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(12, 8, 12, 90),
                              itemCount: visible.length,
                              itemBuilder: (ctx, i) {
                                final it = visible[i];
                                final id = it['id'] as String;
                                final title = (it['title'] ?? 'اخبار') as String;
                                return Card(
                                  child: ListTile(
                                    leading: const CircleAvatar(
                                      backgroundColor: kGreen,
                                      child: Icon(Icons.newspaper,
                                          color: Colors.white),
                                    ),
                                    title: Text(title),
                                    subtitle: Text(
                                      '${it['pages'] ?? 1} صفحے  •  ${it['news'] ?? 0} خبریں  •  ${_when((it['updated'] ?? 0) as int)}',
                                    ),
                                    onTap: () => _openId(id),
                                    trailing: PopupMenuButton<int>(
                                      onSelected: (v) {
                                        if (v == 0) _openId(id);
                                        if (v == 1) _dup(id);
                                        if (v == 2) _del(id, title);
                                      },
                                      itemBuilder: (c) => const [
                                        PopupMenuItem(value: 0,
                                            child: Text('کھولیں')),
                                        PopupMenuItem(value: 1,
                                            child: Text('نقل بنائیں')),
                                        PopupMenuItem(value: 2,
                                            child: Text('حذف کریں')),
                                      ],
                                    ),
                                  ),
                                );
                              },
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
      appBar: AppBar(title: const Text('پیش منظر، شیئر اور محفوظ')),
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

class ImagesScreen extends StatelessWidget {
  const ImagesScreen({super.key, required this.imgs, required this.ext});

  final List<Uint8List> imgs;
  final String ext;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${ext.toUpperCase()} تصاویر'),
        actions: [
          IconButton(
            tooltip: 'سب شیئر کریں',
            icon: const Icon(Icons.share),
            onPressed: () => shareImages(imgs, ext),
          ),
        ],
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: imgs.length,
        itemBuilder: (ctx, i) => Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Image.memory(imgs[i], fit: BoxFit.fitWidth),
              ListTile(
                title: Text('صفحہ ${i + 1}'),
                trailing: IconButton(
                  icon: const Icon(Icons.share),
                  onPressed: () => shareImages([imgs[i]], ext),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            onPressed: () => shareImages(imgs, ext),
            icon: const Icon(Icons.share),
            label: const Text('شیئر کریں / فائلز میں محفوظ کریں'),
          ),
        ),
      ),
    );
  }
}

// ===========================================================================
//  خبروں کا ذخیرہ
// ===========================================================================

class NewsScreen extends StatefulWidget {
  const NewsScreen({
    super.key,
    required this.paper,
    required this.onChanged,
    required this.onAddToPage,
    required this.onAuto,
  });

  final Paper paper;
  final VoidCallback onChanged;
  final void Function(List<NewsItem>) onAddToPage;
  final Future<void> Function(List<NewsItem>, bool, bool) onAuto;

  @override
  State<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends State<NewsScreen> {
  final Set<String> sel = {};
  int filter = -1;
  bool busy = false;

  List<NewsItem> get all => widget.paper.news;

  List<NewsItem> get shown =>
      all.where((e) => filter < 0 || e.category == filter).toList();

  List<NewsItem> get chosen => all.where((e) => sel.contains(e.id)).toList();

  Future<void> _add() async {
    final it = await Navigator.push<NewsItem>(
      context,
      MaterialPageRoute(builder: (_) => const NewsEditScreen()),
    );
    if (it != null) {
      setState(() => all.add(it));
      widget.onChanged();
    }
  }

  Future<void> _edit(NewsItem old) async {
    final it = await Navigator.push<NewsItem>(
      context,
      MaterialPageRoute(builder: (_) => NewsEditScreen(item: old)),
    );
    if (it != null) {
      final i = all.indexWhere((e) => e.id == old.id);
      if (i >= 0) setState(() => all[i] = it);
      widget.onChanged();
    }
  }

  Future<void> _del(NewsItem n) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('خبر حذف کریں؟'),
        content: Text(n.headline.isEmpty ? 'بغیر سرخی' : n.headline),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('نہیں'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف کریں'),
          ),
        ],
      ),
    );
    if (ok == true) {
      setState(() {
        all.removeWhere((e) => e.id == n.id);
        sel.remove(n.id);
      });
      widget.onChanged();
    }
  }

  Future<void> _auto() async {
    var group = true;
    var ad = false;
    final r = await showDialog<List<bool>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('خودکار ترتیب'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'منتخب خبریں ناپ کر نئے صفحات پر لگیں گی۔ متن کٹے گا نہیں۔ بعد میں ہر چیز ہاتھ سے بدل سکتے ہیں۔',
              ),
              CheckboxListTile(
                value: group,
                onChanged: (v) => setS(() => group = v ?? true),
                title: const Text('زمرے کے مطابق الگ صفحات'),
              ),
              CheckboxListTile(
                value: ad,
                onChanged: (v) => setS(() => ad = v ?? false),
                title: const Text('ہر صفحے کے نیچے اشتہار کی پٹی'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('منسوخ'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, [group, ad]),
              child: const Text('ترتیب دیں'),
            ),
          ],
        ),
      ),
    );
    if (r == null) return;
    setState(() => busy = true);
    await widget.onAuto(chosen, r[0], r[1]);
    if (!mounted) return;
    setState(() => busy = false);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final list = shown;
    return Scaffold(
      appBar: AppBar(
        title: const Text('خبروں کا ذخیرہ'),
        actions: [
          IconButton(
            tooltip: 'سب منتخب کریں',
            icon: const Icon(Icons.select_all),
            onPressed: () => setState(() {
              if (sel.length == list.length) {
                sel.clear();
              } else {
                sel.addAll(list.map((e) => e.id));
              }
            }),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.add),
        label: const Text('نئی خبر'),
      ),
      body: Stack(
        children: [
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: DropdownButtonFormField<int>(
                  value: filter,
                  decoration: const InputDecoration(
                    labelText: 'زمرہ',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: [
                    const DropdownMenuItem(value: -1, child: Text('تمام زمرے')),
                    for (var i = 0; i < kCategories.length; i++)
                      DropdownMenuItem(value: i, child: Text(kCategories[i])),
                  ],
                  onChanged: (v) => setState(() => filter = v ?? -1),
                ),
              ),
              Expanded(
                child: list.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'کوئی خبر نہیں۔\n"نئی خبر" دبا کر خبر، کالم، اداریہ یا مضمون لکھیں۔',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 17),
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(8, 8, 8, 100),
                        itemCount: list.length,
                        itemBuilder: (ctx, i) {
                          final n = list[i];
                          return Card(
                            child: ListTile(
                              leading: Checkbox(
                                value: sel.contains(n.id),
                                onChanged: (v) => setState(() {
                                  if (v == true) {
                                    sel.add(n.id);
                                  } else {
                                    sel.remove(n.id);
                                  }
                                }),
                              ),
                              title: Text(
                                n.headline.isEmpty ? 'بغیر سرخی' : n.headline,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                '${kKinds[n.kind]}  •  ${kCategories[n.category]}',
                              ),
                              onTap: () => _edit(n),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () => _del(n),
                              ),
                            ),
                          );
                        },
                      ),
              ),
              Container(
                color: Colors.white,
                padding: const EdgeInsets.all(8),
                child: SafeArea(
                  top: false,
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: sel.isEmpty
                              ? null
                              : () {
                                  widget.onAddToPage(chosen);
                                  Navigator.pop(context);
                                },
                          child: Text('موجودہ صفحے پر (${sel.length})'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton(
                          onPressed: sel.isEmpty ? null : _auto,
                          child: const Text('خودکار ترتیب'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (busy)
            const Positioned.fill(
              child: ColoredBox(
                color: Colors.black38,
                child: Center(child: CircularProgressIndicator()),
              ),
            ),
        ],
      ),
    );
  }
}

class NewsEditScreen extends StatefulWidget {
  const NewsEditScreen({super.key, this.item});

  final NewsItem? item;

  @override
  State<NewsEditScreen> createState() => _NewsEditScreenState();
}

class _NewsEditScreenState extends State<NewsEditScreen> {
  late final TextEditingController head =
      TextEditingController(text: widget.item?.headline ?? '');
  late final TextEditingController sub =
      TextEditingController(text: widget.item?.subhead ?? '');
  late final TextEditingController city =
      TextEditingController(text: widget.item?.city ?? '');
  late final TextEditingController rep =
      TextEditingController(text: widget.item?.reporter ?? '');
  late final TextEditingController date =
      TextEditingController(text: widget.item?.date ?? todayText());
  late final TextEditingController body =
      TextEditingController(text: widget.item?.body ?? '');
  late final TextEditingController cap =
      TextEditingController(text: widget.item?.caption ?? '');
  late int kind = widget.item?.kind ?? 0;
  late int category = widget.item?.category ?? 0;
  late Uint8List? image = widget.item?.image;

  void _save() {
    if (head.text.trim().isEmpty && body.text.trim().isEmpty) {
      toast(context, 'سرخی یا متن لکھیں');
      return;
    }
    Navigator.pop(
      context,
      NewsItem(
        id: widget.item?.id ?? newId(),
        kind: kind,
        headline: head.text.trim(),
        subhead: sub.text.trim(),
        city: city.text.trim(),
        reporter: rep.text.trim(),
        date: date.text.trim(),
        body: body.text.trim(),
        category: category,
        caption: cap.text.trim(),
        image: image,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repLabel =
        kind == 1 ? 'کالم نگار کا نام' : (kind == 3 ? 'مصنف کا نام' : 'رپورٹر کا نام');
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.item == null ? 'نئی خبر' : 'خبر میں تبدیلی'),
        actions: [
          IconButton(
            tooltip: 'محفوظ کریں',
            icon: const Icon(Icons.check),
            onPressed: _save,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          chipsRow('قسم', kKinds, kind, (i) => setState(() => kind = i)),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: DropdownButtonFormField<int>(
              value: category,
              decoration: const InputDecoration(
                labelText: 'زمرہ',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(),
              ),
              items: [
                for (var i = 0; i < kCategories.length; i++)
                  DropdownMenuItem(value: i, child: Text(kCategories[i])),
              ],
              onChanged: (v) => setState(() => category = v ?? 0),
            ),
          ),
          urduField(head, 'سرخی'),
          urduField(sub, kind == 3 ? 'تعارف' : 'ذیلی سرخی'),
          urduField(city, 'شہر / مقام'),
          urduField(rep, repLabel),
          urduField(date, 'تاریخ'),
          urduField(body, 'مکمل متن', lines: 12),
          OutlinedButton.icon(
            onPressed: () async {
              final b = await pickImage();
              if (b != null) setState(() => image = b);
            },
            icon: const Icon(Icons.image),
            label: Text(image == null
                ? (kind == 1 ? 'کالم نگار کی تصویر' : 'تصویر چنیں')
                : 'تصویر شامل ہے، بدلیں'),
          ),
          if (image != null)
            TextButton(
              onPressed: () => setState(() => image = null),
              child: const Text('تصویر ہٹائیں'),
            ),
          const SizedBox(height: 10),
          urduField(cap, 'تصویر کا کیپشن'),
          FilledButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save),
            label: const Text('خبر محفوظ کریں'),
          ),
        ],
      ),
    );
  }
}


/// تیار شدہ اخبارات کے نمونے (ٹیمپلیٹس)
const List<String> kTemplateTitles = [
  'نمونہ 1: تصویری خبروں والا مکمل اخبار',
  'نمونہ 2: اشتہار اور اہم خبروں والا اخبار',
  'نمونہ 3: سرخ پٹی اور بڑی تصاویر والا اخبار',
  'نمونہ 4: چھوٹی تصاویر اور جلی سرخی والا اخبار',
];

class _MiniPainter extends CustomPainter {
  _MiniPainter(this.paper);
  final Paper paper;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final pg = paper.pages.first;
    var y = 3.0;
    final mastH = size.height * 0.13;
    final mc = paper.m.color;
    canvas.drawRect(
        Rect.fromLTWH(3, y, size.width - 6, mastH),
        Paint()
          ..color = mc.computeLuminance() > 0.85
              ? const Color(0xFFBDBDBD)
              : mc.withOpacity(0.9));
    y += mastH + 3;
    final total = pg.rows.fold<int>(0, (a, r) => a + r.flex);
    final avail = size.height - y - 3;
    for (final r in pg.rows) {
      final h = avail * r.flex / total;
      final w = r.blocks.fold<double>(0, (a, b) => a + b.weight);
      var x = size.width - 3;
      for (final b in r.blocks) {
        final bw = (size.width - 6) * b.weight / w;
        final rect = Rect.fromLTWH(x - bw + 1, y + 1, bw - 2, h - 2);
        canvas.drawRect(
            rect,
            Paint()
              ..color = b.photo
                  ? const Color(0xFF90A4AE)
                  : (b.dark ? b.color.withOpacity(0.75) : const Color(0xFFCFD8DC)));
        x -= bw;
      }
      y += h;
    }
    canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = Colors.black26);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class TemplatesScreen extends StatefulWidget {
  const TemplatesScreen({super.key});

  @override
  State<TemplatesScreen> createState() => _TemplatesScreenState();
}

class _TemplatesScreenState extends State<TemplatesScreen> {
  Future<void> _use(int edition) async {
    final c = TextEditingController(text: 'میرا اخبار');
    final title = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${edition + 1}۔ ${kEditionNames[edition]}'),
        content: TextField(
          controller: c,
          textDirection: TextDirection.rtl,
          decoration: const InputDecoration(labelText: 'اخبار کا نام'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('منسوخ'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, c.text.trim()),
            child: const Text('یہ ڈیزائن استعمال کریں'),
          ),
        ],
      ),
    );
    c.dispose();
    if (title == null) return;
    final mast = await loadMastTemplate();
    final p = makePaper(title.isEmpty ? 'میرا اخبار' : title, mast);
    applyEdition(p, edition);
    await ensureFonts(p);
    fixOverflow(p);
    await saveProject(p);
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => NewspaperScreen(paper: p)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('اخبار کے تمام ڈیزائن'),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: Center(
              child: Text('${kEditionNames.length} ڈیزائن',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: Text(
              'اپنی پسند کا صفحہ دیکھ کر منتخب کریں۔ ہر ڈیزائن میں اخبار کا نام، خبریں، سرخیاں، تصاویر، کالم اور اشتہارات بعد میں تبدیل کیے جا سکتے ہیں۔',
              textAlign: TextAlign.center,
            ),
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(10),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 0.67,
              ),
              itemCount: kEditionNames.length,
              itemBuilder: (ctx, i) {
                final p = thumbPaper(i);
                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _use(i),
                    child: Column(
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(7),
                            child: SizedBox.expand(
                              child: CustomPaint(painter: _MiniPainter(p)),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(7, 0, 7, 7),
                          child: Column(
                            children: [
                              Text(
                                '${i + 1}۔ ${kEditionNames[i]}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 5),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton(
                                  onPressed: () => _use(i),
                                  child: const Text('استعمال کریں'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ===========================================================================
//  اخبار ایڈیٹر اسکرین
// ===========================================================================

class NewspaperScreen extends StatefulWidget {
  const NewspaperScreen({super.key, required this.paper, this.store = 'projects'});

  final Paper paper;
  final String store;

  @override
  State<NewspaperScreen> createState() => _NewspaperScreenState();
}

class _NewspaperScreenState extends State<NewspaperScreen>
    with WidgetsBindingObserver {
  late Paper paper = widget.paper;
  int cur = 0;
  int? selBand;
  int? selBlock;
  bool selMast = false;
  bool exporting = false;
  bool fitted = false;
  double viewW = 360;
  double viewH = 400;
  bool focusZoom = true;
  Matrix4? _savedTc;
  Timer? _auto;
  final GlobalKey pageKey = GlobalKey();
  final TransformationController tc = TransformationController();
  late final TextEditingController titleCtl =
      TextEditingController(text: widget.paper.title);
  late final TextEditingController sectionCtl =
      TextEditingController(text: widget.paper.pages.first.section);
  late final TextEditingController cwCtl =
      TextEditingController(text: widget.paper.customW.round().toString());
  late final TextEditingController headerCtl =
      TextEditingController(text: widget.paper.header);
  late final TextEditingController footerCtl =
      TextEditingController(text: widget.paper.footer);
  late final TextEditingController wmCtl =
      TextEditingController(text: widget.paper.watermark);
  late final TextEditingController chCtl =
      TextEditingController(text: widget.paper.customH.round().toString());

  NPage get pg => paper.pages[cur];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    gBodyFont = paper.bodyFont;
    _snap();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && !exporting) _save();
  }

  // فون کو portrait/landscape گھمانے پر صفحے کو نئی اسکرین کے مطابق فٹ کریں۔
  @override
  void didChangeMetrics() {
    if (!mounted) return;
    fitted = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && viewW > 0 && viewH > 0) _fitWidth();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _auto?.cancel();
    saveProject(paper, dir: widget.store);
    tc.dispose();
    titleCtl.dispose();
    sectionCtl.dispose();
    cwCtl.dispose();
    chCtl.dispose();
    super.dispose();
  }

  Future<void> _save({bool msg = false}) async {
    _auto?.cancel();
    await saveProject(paper, dir: widget.store);
    if (msg && mounted) toast(context, 'اخبار محفوظ ہو گیا');
  }

  final List<String> _hist = [];
  int _hi = -1;
  Timer? _histT;

  void _snap() {
    try {
      final j = jsonEncode(paper.toJson());
      if (_hi >= 0 && _hist[_hi] == j) return;
      if (_hi < _hist.length - 1) _hist.removeRange(_hi + 1, _hist.length);
      _hist.add(j);
      if (_hist.length > 30) _hist.removeAt(0);
      _hi = _hist.length - 1;
    } catch (_) {}
  }

  void _restore(int i) {
    try {
      final id = paper.id;
      final np = Paper.fromJson(
          Map<String, dynamic>.from(jsonDecode(_hist[i]) as Map));
      np.id = id;
      setState(() {
        _hi = i;
        paper = np;
        if (cur >= paper.pages.length) cur = paper.pages.length - 1;
        selBand = null;
        selBlock = null;
        selMast = false;
        titleCtl.text = paper.title;
        headerCtl.text = paper.header;
        footerCtl.text = paper.footer;
        wmCtl.text = paper.watermark;
        sectionCtl.text = pg.section;
      });
      ensureFonts(paper).then((_) {
        if (mounted) setState(() {});
      });
      _auto?.cancel();
      _auto = Timer(const Duration(seconds: 2), () => _save());
    } catch (_) {}
  }

  void _undo() {
    _histT?.cancel();
    _snap();
    if (_hi > 0) {
      _restore(_hi - 1);
    } else {
      toast(context, 'مزید واپسی نہیں');
    }
  }

  void _redo() {
    if (_hi < _hist.length - 1) {
      _restore(_hi + 1);
    } else {
      toast(context, 'مزید آگے نہیں');
    }
  }

  void _dirty() {
    _auto?.cancel();
    _auto = Timer(const Duration(seconds: 2), () {
      _save();
    });
    _histT?.cancel();
    _histT = Timer(const Duration(milliseconds: 600), _snap);
  }

  Block? get _selBlock {
    final bi = selBand, ki = selBlock;
    if (bi == null || ki == null) return null;
    if (bi >= pg.rows.length || ki >= pg.rows[bi].blocks.length) return null;
    return pg.rows[bi].blocks[ki];
  }

  Future<void> _tool(String v) async {
    if (v == 'find') {
      if (await showFindReplace(context, paper)) {
        _deselect();
        _refresh();
      }
    } else if (v == 'stats') {
      showStats(context, paper);
    } else if (v == 'sample') {
      fillRealistic(paper);
      _deselect();
      _refresh();
      toast(context, 'نمونہ خبریں بھر گئیں۔ اب ہر خبر پر ٹیپ کر کے بدلیں');
    } else if (v == 'today') {
      paper.m.date = todayText();
      paper.m.day = todayDay();
      paper.m.hijri = hijriToday();
      _deselect();
      _refresh();
      toast(context, 'آج کی تاریخ لگ گئی (ہجری تاریخ تقریبی ہے، ضرورت ہو تو بدل لیں)');
    } else if (v == 'names') {
      final n = await showNameIdeas(context);
      if (n != null) {
        paper.m.name = n[0];
        paper.m.tagline = n[1];
        _deselect();
        _refresh();
      }
    } else if (v == 'toc') {
      final at = buildToc(paper, cur + 1);
      _dirty();
      _goPage(at);
      toast(context, 'فہرست مضامین تیار ہو گئی۔ سرخیاں بدلیں تو دوبارہ بنائیں');
    } else if (v == 'footnote') {
      _addBandAfter(newFootnote(paper.cols), math.max(1, (_sumFlex() * 0.08).round()));
    } else if (v == 'book') {
      final k = await showDialog<int>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: const Text('کتاب کا صفحہ شامل کریں'),
          children: [
            for (var i = 0; i < kBookPageNames.length; i++)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, i),
                child: Text(kBookPageNames[i]),
              ),
          ],
        ),
      );
      if (k == null) return;
      var ch = 1;
      for (final e in paper.pages) {
        if (e.section.startsWith('باب')) ch++;
      }
      final at = k == 0 ? 0 : (k == 6 ? paper.pages.length : cur + 1);
      paper.pages.insert(at, bookPage(k, paper.cols, ch));
      _dirty();
      _goPage(at);
    } else if (v == 'grid') {
      setState(() => _grid = !_grid);
    } else if (v == 'sym') {
      showSymbolGallery(context);
    } else if (v == 'saveStyle' || v == 'applyStyle') {
      final b = _selBlock;
      if (b == null) {
        toast(context, 'پہلے کسی خبر یا خانے پر ٹیپ کر کے اسے منتخب کریں');
        return;
      }
      if (v == 'saveStyle') {
        await saveStyleFromBlock(context, b);
      } else if (await pickAndApplyStyle(context, b)) {
        final bi = selBand!, ki = selBlock!;
        _deselect();
        _refresh();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _select(bi, ki);
        });
      }
    }
  }

  Future<void> _saveAsDesign() async {
    final c = TextEditingController(text: paper.title);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('میرے ڈیزائن میں محفوظ کریں'),
        content: TextField(
          controller: c,
          decoration: const InputDecoration(labelText: 'ڈیزائن کا نام'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('منسوخ')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, c.text.trim()),
              child: const Text('محفوظ کریں')),
        ],
      ),
    );
    if (name == null) return;
    final d = clonePaper(paper);
    d.title = name.isEmpty ? paper.title : name;
    await saveProject(d, dir: 'designs');
    if (mounted) toast(context, 'ڈیزائن "${d.title}" محفوظ ہو گیا');
  }

  void _mut(VoidCallback f) {
    setState(f);
    _dirty();
  }

  void _refresh() => _mut(() {});

  void _deselect() {
    _restoreZoom();
    setState(() {
      selBand = null;
      selBlock = null;
      selMast = false;
    });
  }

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

  double get _pageH => kPageW * paperRatio(paper);

  /// صفحہ اسکرین کے بیچ میں رکھنا (چھوٹا ہو تو بیچ میں، بڑا ہو تو کنارے سے باہر نہ جائے)
  Matrix4 _centered(double sc, double tx, double ty) {
    final w = kPageW * sc;
    final h = _pageH * sc;
    if (w <= viewW) {
      tx = (viewW - w) / 2;
    } else {
      tx = tx.clamp(viewW - w, 0.0).toDouble();
    }
    if (h <= viewH) {
      ty = (viewH - h) / 2;
    } else {
      ty = ty.clamp(viewH - h, 0.0).toDouble();
    }
    return Matrix4.identity()
      ..translate(tx, ty)
      ..scale(sc, sc, 1);
  }

  void _settle() {
    final m = tc.value;
    final sc = m.getMaxScaleOnAxis();
    final t = m.getTranslation();
    tc.value = _centered(sc, t.x, t.y);
  }

  void _fitWidth() {
    _savedTc = null;
    tc.value = _centered(viewW / kPageW, 0, 0);
  }

  void _fit() {
    final s = math.min(viewW / kPageW, viewH / _pageH);
    _savedTc = null;
    tc.value = _centered(s, 0, 0);
  }

  double get _scale => tc.value.getMaxScaleOnAxis();

  void _zoomBy(double f) {
    _savedTc = null;
    final old = _scale;
    final ns = (old * f).clamp(0.1, 5.0);
    final k = ns / old;
    final cx = viewW / 2, cy = viewH / 2;
    final tr = tc.value.getTranslation();
    // اسکرین کے بیچ والے نقطے کو جگہ پر رکھ کر ضرب
    final tx = cx - (cx - tr.x) * k;
    final ty = cy - (cy - tr.y) * k;
    tc.value = _centered(ns, tx, ty);
  }

  /// لکھتے وقت وہ حصہ ذرا بڑا کر کے سامنے لانا
  void _focusBlock() {
    if (!focusZoom || selBand == null || selBlock == null) return;
    if (selBand! >= pg.rows.length ||
        selBlock! >= pg.rows[selBand!].blocks.length) {
      return;
    }
    _savedTc ??= tc.value.clone();
    final r = blockRect(paper, pg, selBand!, selBlock!);
    final s = math.min(
      math.min(viewW * 0.95 / r.width, viewH * 0.95 / r.height),
      3.0,
    );
    final sc = math.max(s, viewW / kPageW);
    final dx = viewW / 2 - r.center.dx * sc;
    final dy = viewH / 2 - r.center.dy * sc;
    tc.value = _centered(sc, dx, dy);
  }

  void _restoreZoom() {
    final m = _savedTc;
    if (m != null) {
      tc.value = m;
      _savedTc = null;
    }
  }

  /// گھسیٹ کر چھوڑنا: zone 0 اوپر نئی پٹی، 1 نیچے نئی پٹی، 2 بائیں، 3 دائیں
  void _drop(int fb, int fi, int tb, int ti, int zone) {
    // Drag/drop indices can become stale if a row changes during a gesture.
    if (fb < 0 ||
        tb < 0 ||
        fb >= pg.rows.length ||
        tb >= pg.rows.length) {
      return;
    }
    final fromBand = pg.rows[fb];
    final toBand = pg.rows[tb];
    if (fi < 0 ||
        fi >= fromBand.blocks.length ||
        ti < 0 ||
        ti >= toBand.blocks.length) {
      return;
    }
    final moving = fromBand.blocks[fi];
    final target = toBand.blocks[ti];
    if (identical(moving, target)) return;
    fromBand.blocks.removeAt(fi);
    if (fromBand.blocks.isEmpty) pg.rows.remove(fromBand);
    if (zone <= 1) {
      moving.wscale = 1;
      moving.span = paper.cols;
      final nb = Band(flex: toBand.flex, blocks: [moving]);
      final at = pg.rows.indexOf(toBand);
      pg.rows.insert(zone == 0 ? at : at + 1, nb);
      normalizeBand(nb, paper.cols);
    } else {
      final idx = toBand.blocks.indexOf(target);
      toBand.blocks.insert(zone == 3 ? idx : idx + 1, moving);
      moving.wscale = 1;
      normalizeBand(toBand, paper.cols);
    }
    if (fromBand.blocks.isNotEmpty) normalizeBand(fromBand, paper.cols);
    final nbIdx = pg.rows.indexWhere((r) => r.blocks.contains(moving));
    _mut(() {
      selBand = nbIdx < 0 ? null : nbIdx;
      selBlock = nbIdx < 0 ? null : pg.rows[nbIdx].blocks.indexOf(moving);
      selMast = false;
    });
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
    _mut(() => selBlock = j);
  }

  void _moveBand(int d) {
    final i = selBand!;
    final j = i + d;
    if (j < 0 || j >= pg.rows.length) return;
    final t = pg.rows[i];
    pg.rows[i] = pg.rows[j];
    pg.rows[j] = t;
    _mut(() => selBand = j);
  }

  void _deleteBlock() {
    final band = pg.rows[selBand!];
    band.blocks.removeAt(selBlock!);
    if (band.blocks.isEmpty) pg.rows.removeAt(selBand!);
    selBand = null;
    selBlock = null;
    _refresh();
  }

  void _deleteBand() {
    pg.rows.removeAt(selBand!);
    selBand = null;
    selBlock = null;
    _refresh();
  }

  void _duplicateBlock() {
    final band = pg.rows[selBand!];
    band.blocks.insert(selBlock! + 1, band.blocks[selBlock!].copy());
    _mut(() => selBlock = selBlock! + 1);
  }

  void _addHere(Block nb) {
    final band = pg.rows[selBand!];
    band.blocks.add(nb);
    _mut(() => selBlock = band.blocks.length - 1);
  }

  void _addBandAfter(Block nb, [int flex = 3]) {
    final at = selBand == null ? pg.rows.length : selBand! + 1;
    pg.rows.insert(at, Band(flex: flex, blocks: [nb]));
    _mut(() {
      selBand = at;
      selBlock = 0;
      selMast = false;
    });
  }

  int _sumFlex() {
    var s = 0;
    for (final r in pg.rows) {
      s += r.flex;
    }
    return s < 1 ? 6 : s;
  }

  Future<void> _copyToPage() async {
    if (selBand == null ||
        selBlock == null ||
        selBand! >= pg.rows.length ||
        selBlock! >= pg.rows[selBand!].blocks.length) {
      return;
    }
    final blk = pg.rows[selBand!].blocks[selBlock!];
    final to = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('کس صفحے پر نقل بھیجیں؟'),
        children: [
          for (var i = 0; i < paper.pages.length; i++)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, i),
              child: Text('صفحہ ${i + 1}  ${paper.pages[i].section}'),
            ),
        ],
      ),
    );
    if (!mounted || to == null || to < 0 || to >= paper.pages.length) {
      return;
    }
    final c = blk.copy();
    c.span = paper.cols;
    c.wscale = 1;
    _mut(() => paper.pages[to].rows.add(Band(flex: 3, blocks: [c])));
    if (mounted) toast(context, 'خبر صفحہ ${to + 1} پر شامل ہو گئی');
  }

  Future<void> _applyEditionUI(int k) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('پورا شمارہ بدلیں؟'),
        content: Text(
            '"${kEditionNames[k]}" کے مطابق تمام صفحات نئے بن جائیں گے۔ موجودہ صفحات مٹ جائیں گے۔'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('نہیں'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('ہاں، بنائیں'),
          ),
        ],
      ),
    );
    if (!mounted || ok != true) return;
    applyEdition(paper, k);
    await ensureFonts(paper);
    fixOverflow(paper);
    if (!mounted) return;
    setState(() {});
    _dirty();
    _goPage(0);
  }

  Future<void> _exportNews(int type) async {
    if (selBand == null ||
        selBlock == null ||
        selBand! >= pg.rows.length ||
        selBlock! >= pg.rows[selBand!].blocks.length) {
      return;
    }
    final blk = pg.rows[selBand!].blocks[selBlock!];
    final tmp = singleNewsPaper(paper, blk);
    await ensureFonts(paper);
    if (!mounted) return;
    final key = GlobalKey();
    final entry = OverlayEntry(
      builder: (_) => Positioned(
        left: -6000,
        top: 0,
        child: Material(
          type: MaterialType.transparency,
          child: RepaintBoundary(
            key: key,
            child: PaperView(
              paper: tmp,
              pageIndex: 0,
              selBand: null,
              selBlock: null,
              selMast: false,
              export: true,
              onBlock: (a, b) {},
              onMast: () {},
              onEmpty: () {},
            ),
          ),
        ),
      ),
    );
    setState(() => exporting = true);
    Overlay.of(context).insert(entry);
    Uint8List? out;
    try {
      await GoogleFonts.pendingFonts();
      await Future<void>.delayed(const Duration(milliseconds: 500));
      await WidgetsBinding.instance.endOfFrame;
      out = await captureBoundary(key,
          pixelRatio: 2.0, jpg: true, quality: 92);
    } catch (_) {
      out = null;
    }
    entry.remove();
    if (!mounted) return;
    setState(() => exporting = false);
    if (out == null) {
      toast(context, 'خبر تیار نہیں ہو سکی، دوبارہ کوشش کریں');
      return;
    }
    final data = out;
    if (type == 0) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ImagesScreen(imgs: [data], ext: 'jpg')),
      );
    } else {
      final f = paperFormat(tmp);
      final fmt = PdfPageFormat(595, 595 * f.height / f.width);
      openPreview(context, 'khabar.pdf',
          () => imagesToPdf([data], fmt, contain: false));
    }
  }

  void _addPub(int k) {
    final cols = paper.cols;
    final span = math.max(1, (cols / 2).round());
    if (k == 0) {
      _addBandAfter(newTable(span), math.max(3, (_sumFlex() * 0.14).round()));
    } else if (k == 3 || k == 4) {
      _addBandAfter(newShape(cols, k), math.max(1, (_sumFlex() * 0.04).round()));
    } else {
      _addBandAfter(newShape(span, k), math.max(2, (_sumFlex() * 0.12).round()));
    }
  }

  void _addExtra(int k) {
    final cols = paper.cols;
    final span = math.max(1, (cols / 3).round());
    if (k == 0) {
      final bl = newBreaking(cols);
      _mut(() => pg.rows.add(
            Band(flex: math.max(2, (_sumFlex() * 0.1).round()), blocks: [bl]),
          ));
      return;
    }
    final Block bl = k == 1
        ? newWeather(span)
        : k == 2
            ? newPrayer(span)
            : k == 3
                ? newQuote(span)
                : k == 4
                    ? newCartoon(span)
                    : k == 5
                        ? newPuzzle(span)
                        : newNotice(span);
    if (selBand != null && selBand! < pg.rows.length) {
      _addHere(bl);
      return;
    }
    final rest = math.max(1, cols - span);
    _mut(() => pg.rows.add(
          Band(flex: 3, blocks: [bl, newStory(rest, cols: 1)]),
        ));
  }

  void _addAd(int k) {
    final cols = paper.cols;
    if (k == 4) {
      paper.pages.insert(cur + 1, makePage(3, paper.m.color));
      _dirty();
      _goPage(cur + 1);
      return;
    }
    if (k == 5) {
      final ad = newAd(cols)..headSize = 22;
      _mut(() => pg.rows.add(
            Band(flex: math.max(1, (_sumFlex() * 0.12).round()), blocks: [ad]),
          ));
      return;
    }
    if (k == 3) {
      _mut(() => pg.rows.add(Band(flex: _sumFlex(), blocks: [newFull(cols)])));
      return;
    }
    final span = k == 0
        ? math.max(1, (cols / 3).round())
        : (k == 1
            ? math.max(1, (cols / 2).round())
            : math.max(1, (cols * 2 / 3).round()));
    if (k == 0 && selBand != null && selBand! < pg.rows.length) {
      _addHere(newAd(span));
      return;
    }
    final rest = math.max(1, cols - span);
    _mut(() => pg.rows.add(
          Band(
            flex: k == 2 ? 4 : 3,
            blocks: [newAd(span), newStory(rest, cols: 1)],
          ),
        ));
  }

  void _movePage(int d) {
    final j = cur + d;
    if (j < 0 || j >= paper.pages.length) return;
    final t = paper.pages[cur];
    paper.pages[cur] = paper.pages[j];
    paper.pages[j] = t;
    _dirty();
    _goPage(j);
  }

  void _dupPage() {
    paper.pages.insert(cur + 1, pg.copy());
    _dirty();
    _goPage(cur + 1);
  }

  void _delPage() {
    if (paper.pages.length < 2) return;
    paper.pages.removeAt(cur);
    _dirty();
    _goPage(cur >= paper.pages.length ? paper.pages.length - 1 : cur);
  }

  Future<void> _sample() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('8 صفحات کا نمونہ اخبار'),
        content: const Text(
          'موجودہ تمام صفحات کی جگہ 8 صفحات کا نمونہ اخبار آ جائے گا: پہلا صفحہ، مقامی، قومی، بین الاقوامی، کاروبار، کھیل، کالم و اداریہ، اشتہارات۔',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('نہیں'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('ہاں، بنائیں'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    paper.pages = makeSampleIssue(paper.m.color);
    _dirty();
    _goPage(0);
  }

  Future<void> _fixAll() async {
    await ensureFonts(paper);
    fixOverflow(paper);
    _refresh();
    if (mounted) toast(context, 'سب صفحات کی پٹیاں متن کے مطابق ٹھیک کر دی گئیں');
  }

  void _openNews() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => NewsScreen(
          paper: paper,
          onChanged: _dirty,
          onAddToPage: (items) {
            _mut(() {
              for (final n in items) {
                pg.rows.add(Band(
                  flex: 4,
                  blocks: [blockFromNews(n, paper.cols, paper.cols, hs: 30)],
                ));
              }
              selBand = null;
              selBlock = null;
              selMast = false;
            });
            toast(context, 'خبریں صفحے پر شامل ہو گئیں');
          },
          onAuto: (items, g, ad) async {
            final pgs = await autoPages(paper, items, group: g, bottomAd: ad);
            if (pgs.isEmpty) return;
            paper.pages.insertAll(cur + 1, pgs);
            _dirty();
            _goPage(cur + 1);
          },
        ),
      ),
    );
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
              for (var i = 0; i < kTemplateNames.length; i++)
                ListTile(
                  leading: const Icon(Icons.newspaper, color: kGreen),
                  title: Text(kTemplateNames[i]),
                  onTap: () async {
                    Navigator.pop(ctx);
                    if (!newPage) {
                      final replace = await showDialog<bool>(
                        context: context,
                        builder: (dialogContext) => AlertDialog(
                          title: const Text('صفحہ تبدیل کریں؟'),
                          content: const Text(
                            'اس صفحے کا موجودہ متن، خبریں، تصاویر اور اشتہارات نئے نمونے سے بدل جائیں گے۔ اگر مواد محفوظ رکھنا ہے تو پہلے صفحے کی نقل بنا لیں۔ کیا آپ واقعی صفحہ تبدیل کرنا چاہتے ہیں؟',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(dialogContext, false),
                              child: const Text('واپس جائیں'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(dialogContext, true),
                              child: const Text('صفحہ تبدیل کریں'),
                            ),
                          ],
                        ),
                      );
                      if (replace != true || !mounted) return;
                    }
                    final np = makePage(i, paper.m.color);
                    if (newPage) {
                      paper.pages.insert(cur + 1, np);
                      _dirty();
                      _goPage(cur + 1);
                    } else {
                      paper.pages[cur] = np;
                      _dirty();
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

  // ------------------------------ ایکسپورٹ ---------------------------------

  void _exportSheet() {
    var type = 0;
    var all = true;
    const names = [
      'پرنٹ PDF',
      'سوشل میڈیا PDF',
      'PNG تصاویر',
      'JPG تصاویر',
    ];
    const descs = [
      'اخبار کے اپنے سائز میں، اعلیٰ کوالٹی، پرنٹنگ پریس کے لیے',
      'A4 سائز، چھوٹی فائل، موبائل پر آسانی سے کھلنے والی',
      'ہر صفحہ الگ PNG تصویر',
      'ہر صفحہ الگ JPG تصویر، فیس بک / انسٹاگرام کے لیے',
    ];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'ایکسپورٹ اور شیئر',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                for (var i = 0; i < names.length; i++)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      type == i
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: kGreen,
                    ),
                    title: Text(names[i]),
                    subtitle: Text(descs[i]),
                    onTap: () => setS(() => type = i),
                  ),
                chipsRow('صفحات', ['تمام صفحات', 'موجودہ صفحہ'], all ? 0 : 1,
                    (i) => setS(() => all = i == 0)),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _doExport(type, all);
                    },
                    icon: const Icon(Icons.ios_share),
                    label: const Text('تیار کریں'),
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'PDF تیار ہونے کے بعد شیئر بٹن سے واٹس ایپ، فیس بک، ٹیلیگرام، جی میل، بلوٹوتھ وغیرہ پر بھیج سکتے ہیں، اور پرنٹ بٹن میں "Save as PDF" سے موبائل میں محفوظ کر سکتے ہیں۔',
                  style: TextStyle(fontSize: 13, color: Colors.black54),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _doExport(int type, bool all) async {
    await ensureFonts(paper);
    final warns = overflowReport(paper);
    if (warns.isNotEmpty) {
      if (!mounted) return;
      final r = await showDialog<int>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('کچھ مواد کٹ رہا ہے'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(
              shrinkWrap: true,
              children: [for (final w in warns.take(12)) Text('• $w')],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, 0),
              child: const Text('منسوخ'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, 1),
              child: const Text('ویسے ہی بنائیں'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, 2),
              child: const Text('خودکار درست کریں'),
            ),
          ],
        ),
      );
      if (r == null || r == 0) return;
      if (r == 2) {
        fixOverflow(paper);
        _refresh();
      }
    }
    if (!mounted) return;

    final keep = cur;
    setState(() {
      selBand = null;
      selBlock = null;
      selMast = false;
      exporting = true;
    });
    await GoogleFonts.pendingFonts();

    final ratio = type == 1 ? 1.25 : (type == 3 ? 1.6 : 2.0);
    final jpg = type != 2;
    final quality = type == 0 ? 92 : (type == 1 ? 78 : 90);
    final out = <Uint8List>[];
    try {
      final idx = all
          ? List<int>.generate(paper.pages.length, (i) => i)
          : <int>[keep];
      for (final i in idx) {
        setState(() => cur = i);
        await Future<void>.delayed(const Duration(milliseconds: 450));
        await WidgetsBinding.instance.endOfFrame;
        out.add(await captureBoundary(
          pageKey,
          pixelRatio: ratio,
          jpg: jpg,
          quality: quality,
        ));
      }
    } catch (_) {
      out.clear();
    }
    if (!mounted) return;
    setState(() {
      exporting = false;
      cur = keep;
    });

    if (out.isEmpty) {
      toast(context, 'صفحے تیار نہیں ہو سکے، دوبارہ کوشش کریں');
      return;
    }
    if (type == 0) {
      final fmt = paperFormat(paper);
      openPreview(context, 'akhbar_print.pdf',
          () => imagesToPdf(out, fmt, contain: false));
    } else if (type == 1) {
      final fmt =
          paper.landscape ? PdfPageFormat.a4.landscape : PdfPageFormat.a4;
      openPreview(context, 'akhbar_social.pdf',
          () => imagesToPdf(out, fmt, contain: true));
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ImagesScreen(imgs: out, ext: type == 2 ? 'png' : 'jpg'),
        ),
      );
    }
  }

  // ------------------------------- پینل ------------------------------------

  int _ptab = 0;
  bool _grid = false;

  Widget _pagePanel() {
    final sk = sizeKeys().contains(paper.sizeKey) ? paper.sizeKey : kSizeBroad;
    final tabNames = ['صفحہ سیٹ اپ', 'سیکشن و ماسٹ', 'شامل کریں', 'نمونے و ڈیزائن', 'صفحات'];
    final tabIcons = [Icons.settings, Icons.title, Icons.add_box, Icons.palette, Icons.description];
    final groups = <List<Widget>>[
      [
        Text(
          'صفحہ ${cur + 1} / ${paper.pages.length}',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        const Text(
          'کسی خبر، تصویر یا اخبار کے نام پر ٹیپ کریں تاکہ اسے بدل سکیں۔ دو انگلیوں سے صفحہ بڑا چھوٹا کریں۔',
        ),
        const SizedBox(height: 12),
        editField(titleCtl, 'اخبار کا نام (فائل)', (v) {
          paper.title = v;
          _dirty();
        }),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DropdownButtonFormField<String>(
            value: sk,
            decoration: const InputDecoration(
              labelText: 'صفحے کا سائز',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(),
            ),
            items: [
              for (final k in sizeKeys())
                DropdownMenuItem(value: k, child: Text(k)),
            ],
            onChanged: (v) {
              if (v != null) _mut(() => paper.sizeKey = v);
            },
          ),
        ),
        if (paper.sizeKey == kSizeCustom)
          Row(
            children: [
              Expanded(
                child: editField(cwCtl, 'چوڑائی (ملی میٹر)', (v) {
                  final d = double.tryParse(v);
                  if (d != null && d >= 50 && d <= 2000) {
                    _mut(() => paper.customW = d);
                  }
                }, type: TextInputType.number),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: editField(chCtl, 'اونچائی (ملی میٹر)', (v) {
                  final d = double.tryParse(v);
                  if (d != null && d >= 50 && d <= 2000) {
                    _mut(() => paper.customH = d);
                  }
                }, type: TextInputType.number),
              ),
            ],
          ),
        chipsRow('رخ', ['عمودی (Portrait)', 'افقی (Landscape)'],
            paper.landscape ? 1 : 0, (i) => _mut(() => paper.landscape = i == 1)),
        sliderRow('صفحے کا مارجن', paper.margin, 4, 40, (v) {
          _mut(() => paper.margin = v);
        }),
        sliderRow('کالموں کے درمیان فاصلہ', paper.gap, 0, 16, (v) {
          _mut(() => paper.gap = v);
        }),
        sliderRow('صفحے کے کالموں کی تعداد', paper.cols.toDouble(), 1, 8, (v) {
          _mut(() => rescaleCols(paper, v.round()));
        }),
        fontRow('اخبار کا عام فونٹ', paper.bodyFont, (i) {
          _mut(() {
            paper.bodyFont = i;
            gBodyFont = i;
          });
        }),
        colorRow('لکیروں اور حاشیوں کا رنگ', paper.lineColor, (c) {
          _mut(() => paper.lineColor = c);
        }),
        SwitchListTile(
          dense: true,
          title: const Text('صفحہ نمبر دکھائیں'),
          value: paper.pageNos,
          onChanged: (v) => _mut(() => paper.pageNos = v),
        ),
        chipsRow('صفحہ نمبر کا انداز', kPageNoStyles, paper.pageNoStyle,
            (i) => _mut(() => paper.pageNoStyle = i)),
        SwitchListTile(
          dense: true,
          title: const Text('اخباری کاغذ کا رنگ (ہلکا کریم)'),
          value: paper.pageColor.value == 0xFFF7F1E1,
          onChanged: (v) => _mut(() =>
              paper.pageColor = v ? const Color(0xFFF7F1E1) : Colors.white),
        ),
      ],
      [
        editField(sectionCtl, 'اس صفحے کا نام (سیکشن)', (v) {
          pg.section = v;
          _refresh();
        }),
        Wrap(
          spacing: 6,
          runSpacing: 2,
          children: [
            for (final s in kSectionNames)
              ActionChip(
                label: Text(s),
                onPressed: () {
                  pg.section = s;
                  sectionCtl.text = s;
                  _refresh();
                },
              ),
          ],
        ),
        SwitchListTile(
          dense: true,
          title: const Text('اس صفحے پر اخبار کی پوری پیشانی'),
          value: pg.showMast,
          onChanged: (v) => _mut(() => pg.showMast = v),
        ),
        OutlinedButton.icon(
          onPressed: _selectMast,
          icon: const Icon(Icons.title),
          label: const Text('اخبار کا نام، لوگو اور ماسٹ ہیڈ بدلیں'),
        ),
        const Divider(),
        const Text('ماسٹر صفحہ (ہر صفحے پر خود لگے گا)',
            style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        editField(headerCtl, 'ہیڈر (صفحے کے اوپر)', (v) {
          paper.header = v;
          _dirty();
          setState(() {});
        }),
        editField(footerCtl, 'فوٹر (صفحے کے نیچے)', (v) {
          paper.footer = v;
          _dirty();
          setState(() {});
        }),
        editField(wmCtl, 'واٹر مارک (ہلکا بڑا لفظ)', (v) {
          paper.watermark = v;
          _dirty();
          setState(() {});
        }),
        SwitchListTile(
          dense: true,
          title: const Text('ہر صفحے پر بارڈر'),
          value: paper.pageBorder,
          onChanged: (v) => _mut(() => paper.pageBorder = v),
        ),
      ],
      [
        const SizedBox(height: 12),
        const Text('نئی پٹی شامل کریں:'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            ActionChip(
              label: const Text('خبر'),
              onPressed: () =>
                  _addBandAfter(newStory(paper.cols, cols: 3)),
            ),
            ActionChip(
              label: const Text('تصویر'),
              onPressed: () => _addBandAfter(newPhoto(paper.cols)),
            ),
            ActionChip(
              label: const Text('سیکشن پٹی'),
              onPressed: () => _addBandAfter(
                newSection(paper.cols, 'سیکشن کا نام', paper.m.color),
                1,
              ),
            ),
            ActionChip(
              label: const Text('کالم'),
              onPressed: () => _addBandAfter(
                newAuthor(math.max(1, (paper.cols / 3).round())),
              ),
            ),
            ActionChip(
              label: const Text('اداریہ'),
              onPressed: () => _addBandAfter(newEditorial(paper.cols)),
            ),
            ActionChip(
              label: const Text('مضمون'),
              onPressed: () => _addBandAfter(newArticle(paper.cols)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Text('خاص ڈبے (اخبار والے):'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final e in const [
              MapEntry(0, 'فوری خبر پٹی'),
              MapEntry(1, 'موسم'),
              MapEntry(2, 'اوقاتِ نماز'),
              MapEntry(3, 'اقتباس'),
              MapEntry(4, 'کارٹون'),
              MapEntry(5, 'پہیلی'),
              MapEntry(6, 'اعلان'),
            ])
              ActionChip(
                avatar: const Icon(Icons.star, size: 18),
                label: Text(e.value),
                onPressed: () => _addExtra(e.key),
              ),
          ],
        ),
        const SizedBox(height: 12),
        const Text('جدول اور شکلیں:'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final e in const [
              MapEntry(0, 'جدول (ٹیبل)'),
              MapEntry(1, 'چوکور'),
              MapEntry(2, 'دائرہ'),
              MapEntry(3, 'لکیر'),
              MapEntry(4, 'تیر'),
            ])
              ActionChip(
                avatar: const Icon(Icons.add_box, size: 18),
                label: Text(e.value),
                onPressed: () => _addPub(e.key),
              ),
          ],
        ),
        const SizedBox(height: 12),
        const Text('اشتہار شامل کریں:'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final e in const [
              MapEntry(0, 'چھوٹا'),
              MapEntry(1, 'درمیانہ'),
              MapEntry(2, 'بڑا'),
              MapEntry(3, 'آدھا صفحہ'),
              MapEntry(4, 'پورا صفحہ'),
              MapEntry(5, 'نچلی پٹی'),
            ])
              ActionChip(
                avatar: const Icon(Icons.campaign, size: 18),
                label: Text(e.value),
                onPressed: () => _addAd(e.key),
              ),
          ],
        ),
      ],
      [
        const SizedBox(height: 12),
        const Text('مکمل شمارہ نمونے کے مطابق بنائیں:'),
        const SizedBox(height: 6),
        FilledButton.icon(
          onPressed: () async {
            final k = await pickEditionVisual(context);
            if (k != null) _applyEditionUI(k);
          },
          icon: const Icon(Icons.grid_view),
          label: const Text('نمونے تصویر میں دیکھ کر چنیں'),
        ),
        const SizedBox(height: 12),
        const Text('اخبار کا ڈیزائن بدلیں (رنگ، ماسٹ ہیڈ، پس منظر):'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final d in kDesigns)
              ActionChip(
                avatar: CircleAvatar(backgroundColor: d.color),
                label: Text(d.name),
                onPressed: () => _mut(() => applyDesign(paper, d)),
              ),
          ],
        ),
        colorRow('پورے اخبار کے صفحے کا رنگ', paper.pageColor, (c) {
          _mut(() => paper.pageColor = c);
        }, colors: kBgPalette),
        colorRow('اس صفحے کے سب خانوں کا پس منظر', null, (c) {
          _mut(() {
            for (final r in pg.rows) {
              for (final b in r.blocks) {
                b.bg = c;
              }
            }
          });
        }, colors: kBgPalette),
      ],
      [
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
            OutlinedButton(
              onPressed: () => _movePage(-1),
              child: const Text('صفحہ پہلے'),
            ),
            OutlinedButton(
              onPressed: () => _movePage(1),
              child: const Text('صفحہ بعد میں'),
            ),
            if (paper.pages.length > 1)
              TextButton(
                onPressed: _delPage,
                child: const Text('یہ صفحہ حذف',
                    style: TextStyle(color: Colors.red)),
              ),
          ],
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: _openNews,
          icon: const Icon(Icons.article),
          label: const Text('خبروں کا ذخیرہ اور خودکار ترتیب'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _fixAll,
          icon: const Icon(Icons.auto_fix_high),
          label: const Text('متن کٹنے کی خودکار درستی (سب صفحات)'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _sample,
          icon: const Icon(Icons.library_books),
          label: const Text('8 صفحات کا نمونہ اخبار لگائیں'),
        ),
      ],
    ];
    return Column(
      children: [
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            children: [
              for (var t = 0; t < tabNames.length; t++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: ChoiceChip(
                    avatar: Icon(tabIcons[t], size: 18, color: _ptab == t ? Colors.white : Colors.black54),
                    label: Text(tabNames[t]),
                    labelStyle: TextStyle(color: _ptab == t ? Colors.white : Colors.black87, fontWeight: FontWeight.bold),
                    selectedColor: kGreen,
                    selected: _ptab == t,
                    onSelected: (_) => setState(() => _ptab = t),
                  ),
                ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [...groups[_ptab], const SizedBox(height: 24)],
          ),
        ),
      ],
    );
  }

  Widget _zbtn(IconData ic, String tip, VoidCallback f) {
    return Material(
      color: Colors.white.withOpacity(0.92),
      shape: const CircleBorder(),
      elevation: 3,
      child: IconButton(
        tooltip: tip,
        icon: Icon(ic),
        onPressed: f,
      ),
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
        onDuplicate: _duplicateBlock,
        onMove: _moveBlock,
        onAddHere: _addHere,
        onBandMove: _moveBand,
        onBandDelete: _deleteBand,
        onAddBand: (b) => _addBandAfter(b),
        onFocus: _focusBlock,
        onExportNews: _exportNews,
        onCopyTo: _copyToPage,
      );
    }
    return _pagePanel();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(paper.title, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'واپس لائیں (Undo)',
            icon: const Icon(Icons.undo),
            onPressed: _undo,
          ),
          IconButton(
            tooltip: 'دوبارہ کریں (Redo)',
            icon: const Icon(Icons.redo),
            onPressed: _redo,
          ),
          IconButton(
            tooltip: 'میرے ڈیزائن میں محفوظ کریں',
            icon: const Icon(Icons.bookmark_add),
            onPressed: _saveAsDesign,
          ),
          PopupMenuButton<String>(
            tooltip: 'ٹولز',
            icon: const Icon(Icons.build),
            onSelected: _tool,
            itemBuilder: (c) => const [
              PopupMenuItem(value: 'find', child: Text('لفظ تلاش / تبدیل کریں')),
              PopupMenuItem(value: 'stats', child: Text('الفاظ اور صفحات کی گنتی')),
              PopupMenuItem(value: 'sample', child: Text('نمونہ خبریں بھریں (حقیقت نما)')),
              PopupMenuItem(value: 'today', child: Text('آج کی تاریخ (عیسوی اور ہجری) لگائیں')),
              PopupMenuItem(value: 'names', child: Text('اخبار کے نام کی تجاویز')),
              PopupMenuItem(value: 'toc', child: Text('فہرست مضامین بنائیں / تازہ کریں')),
              PopupMenuItem(value: 'footnote', child: Text('فٹ نوٹ / حواشی کا خانہ')),
              PopupMenuItem(value: 'book', child: Text('کتاب کا صفحہ (سرورق، باب، انتساب...)')),
              PopupMenuItem(value: 'grid', child: Text('گرڈ دکھائیں / چھپائیں')),
              PopupMenuItem(value: 'sym', child: Text('علامات کی گیلری (﷽ ﷺ ...)')),
              PopupMenuItem(value: 'applyStyle', child: Text('منتخب خبر پر اسٹائل لگائیں')),
              PopupMenuItem(value: 'saveStyle', child: Text('منتخب خبر کا اسٹائل محفوظ کریں')),
            ],
          ),
          IconButton(
            tooltip: 'خبریں',
            icon: const Icon(Icons.article),
            onPressed: _openNews,
          ),
          IconButton(
            tooltip: 'محفوظ کریں',
            icon: const Icon(Icons.save),
            onPressed: () => _save(msg: true),
          ),
          IconButton(
            tooltip: 'پورا صفحہ',
            icon: const Icon(Icons.fit_screen),
            onPressed: _fit,
          ),
          IconButton(
            tooltip: 'ایکسپورٹ / شیئر',
            icon: const Icon(Icons.ios_share),
            onPressed: _exportSheet,
          ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              Expanded(
                flex: 5,
                child: LayoutBuilder(
                  builder: (context, cons) {
                    viewW = cons.maxWidth;
                    viewH = cons.maxHeight;
                    if (!fitted) {
                      fitted = true;
                      WidgetsBinding.instance
                          .addPostFrameCallback((_) => _fitWidth());
                    }
                    return Stack(children: [
                    Positioned.fill(child: ColoredBox(
                      color: Colors.grey.shade400,
                      child: InteractiveViewer(
                        transformationController: tc,
                        constrained: false,
                        minScale: 0.1,
                        maxScale: 4,
                        // افقی اسکرول/ٹریک پیڈ حرکت کو غیر ارادی زوم نہ بننے دیں۔
                        scaleFactor: 400,
                        trackpadScrollCausesScale: false,
                        boundaryMargin: const EdgeInsets.all(400),
                        onInteractionEnd: (_) => _settle(),
                        child: RepaintBoundary(
                          key: pageKey,
                          child: PaperView(
                            paper: paper,
                            pageIndex: cur,
                            selBand: selBand,
                            selBlock: selBlock,
                            selMast: selMast,
                            export: exporting,
                            onBlock: _select,
                            onMast: _selectMast,
                            onEmpty: _deselect,
                            onDrop: _drop,
                            grid: _grid,
                          ),
                        ),
                      ),
                    )),
                    Positioned(
                      left: 8,
                      top: 8,
                      child: Column(
                        children: [
                          _zbtn(Icons.add, 'بڑا', () => _zoomBy(1.25)),
                          const SizedBox(height: 6),
                          _zbtn(Icons.remove, 'چھوٹا', () => _zoomBy(0.8)),
                          const SizedBox(height: 6),
                          _zbtn(Icons.fit_screen, 'پورا صفحہ', _fit),
                          const SizedBox(height: 6),
                          _zbtn(Icons.swap_horiz, 'چوڑائی کے برابر', _fitWidth),
                          const SizedBox(height: 6),
                          _zbtn(
                            focusZoom ? Icons.center_focus_strong : Icons.center_focus_weak,
                            focusZoom ? 'لکھتے وقت بڑا: چالو' : 'لکھتے وقت بڑا: بند',
                            () => setState(() => focusZoom = !focusZoom),
                          ),
                        ],
                      ),
                    ),
                    ]);
                  },
                ),
              ),
              Container(
                color: Colors.white,
                height: 52,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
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
          if (exporting)
            const Positioned.fill(
              child: ColoredBox(
                color: Colors.black45,
                child: Center(
                  child: Card(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(),
                          SizedBox(height: 14),
                          Text('صفحے تیار ہو رہے ہیں...'),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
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
  final im = d.image == null ? null : pw.MemoryImage(d.image!);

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
              if (im != null) ...[
                pw.SizedBox(height: 10 * s),
                pw.SizedBox(
                  height: 120 * mm * s,
                  child: pw.ClipRect(
                    child: pw.Image(im, fit: pw.BoxFit.cover),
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

// ===========================================================================
//  میری اخباری لائبریری: اصل ٹیمپلیٹس / میرے ڈیزائن / آج کے اور سابقہ شمارے
// ===========================================================================

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  List<Map<String, dynamic>> designs = [];
  List<Map<String, dynamic>> issues = [];
  Set<String> favs = {};
  final Map<int, Paper> _samples = {};
  String q = '';
  bool byName = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final d = await listProjects(dir: 'designs');
    final i = await listProjects(dir: 'issues');
    final f = await loadFavs();
    if (!mounted) return;
    setState(() {
      designs = d;
      issues = i;
      favs = f;
    });
  }

  Future<void> _toggleFav(String key) async {
    setState(() {
      if (!favs.remove(key)) favs.add(key);
    });
    await saveFavs(favs);
  }

  Paper _sample(int k) {
    return _samples.putIfAbsent(k, () {
      final p = makePaper('نمونہ', null);
      applyEdition(p, k);
      return p;
    });
  }

  Future<String?> _ask(String title, String initial, {String ok = 'ٹھیک ہے'}) {
    final c = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, decoration: const InputDecoration(labelText: 'نام')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('منسوخ')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: Text(ok)),
        ],
      ),
    );
  }

  Future<void> _openEditor(Paper p, String store) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => NewspaperScreen(paper: p, store: store)),
    );
    _load();
  }

  // ---------------- اصل ٹیمپلیٹ سے نئی کاپی ----------------
  Future<void> _useTemplate(int k) async {
    final t = await _ask(kEditionNames[k], 'میرا اخبار', ok: 'نئی کاپی بنائیں');
    if (t == null) return;
    final mast = await loadMastTemplate();
    final p = makePaper(t.isEmpty ? 'میرا اخبار' : t, mast);
    applyEdition(p, k);
    await ensureFonts(p);
    fixOverflow(p);
    await saveProject(p);
    if (!mounted) return;
    await _openEditor(p, 'projects');
  }

  // ---------------- محفوظ ڈیزائن ----------------
  Future<void> _saveFromProject() async {
    final list = await listProjects();
    if (!mounted) return;
    if (list.isEmpty) {
      toast(context, 'پہلے کوئی اخبار بنائیں، پھر اسے ڈیزائن میں محفوظ کریں');
      return;
    }
    final id = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('کون سا اخبار ڈیزائن بنانا ہے؟'),
        children: [
          for (final m in list)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, m['id'] as String),
              child: Text('${m['title'] ?? 'اخبار'}'),
            ),
        ],
      ),
    );
    if (id == null) return;
    final p = await loadProject(id);
    if (p == null) return;
    final n = await _ask('ڈیزائن کا نام', p.title, ok: 'محفوظ کریں');
    if (n == null) return;
    final d = clonePaper(p);
    d.title = n.isEmpty ? p.title : n;
    await saveProject(d, dir: 'designs');
    if (mounted) toast(context, 'ڈیزائن محفوظ ہو گیا');
    _load();
  }

  Future<void> _preview(Paper p) async {
    await ensureFonts(p);
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        child: SizedBox(
          width: 260,
          height: 400,
          child: Stack(
            children: [
              Positioned.fill(child: CustomPaint(painter: _MiniPainter(p))),
              Positioned(
                top: 4,
                left: 4,
                child: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _rename(String id, String dir, String old) async {
    final n = await _ask('نام تبدیل کریں', old);
    if (n == null || n.isEmpty) return;
    final p = await loadProject(id, dir: dir);
    if (p == null) return;
    p.title = n;
    await saveProject(p, dir: dir);
    _load();
  }

  Future<void> _dup(String id, String dir) async {
    await duplicateProject(id, dir: dir);
    if (mounted) toast(context, 'نقل بن گئی');
    _load();
  }

  Future<void> _del(String id, String dir, String title) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف کریں؟'),
        content: Text('"$title" ہمیشہ کے لیے مٹ جائے گا۔'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('نہیں')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف کریں')),
        ],
      ),
    );
    if (ok != true) return;
    await deleteProject(id, dir: dir);
    _load();
  }

  Future<void> _editDesign(String id) async {
    final p = await loadProject(id, dir: 'designs');
    if (p == null) return;
    await ensureFonts(p);
    if (!mounted) return;
    await _openEditor(p, 'designs');
  }

  // ---------------- نیا شمارہ ----------------
  Future<void> _newIssue({String? designId}) async {
    var id = designId;
    if (id == null) {
      if (designs.isEmpty) {
        toast(context, 'پہلے "میرے ڈیزائن" میں کوئی ڈیزائن محفوظ کریں');
        return;
      }
      id = await showDialog<String>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: const Text('کون سے ڈیزائن سے شمارہ بنانا ہے؟'),
          children: [
            for (final m in designs)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, m['id'] as String),
                child: Text('${m['title'] ?? 'ڈیزائن'}'),
              ),
          ],
        ),
      );
    }
    if (id == null) return;
    final base = await loadProject(id, dir: 'designs');
    if (base == null) return;
    final nameC = TextEditingController(text: '${base.title} — آج کا اخبار');
    final dateC = TextEditingController(text: todayText());
    final dayC = TextEditingController(text: todayDay());
    final issueC = TextEditingController(text: base.m.issue);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('نیا شمارہ'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameC, decoration: const InputDecoration(labelText: 'شمارے کا نام')),
              TextField(controller: dateC, decoration: const InputDecoration(labelText: 'تاریخ')),
              TextField(controller: dayC, decoration: const InputDecoration(labelText: 'دن')),
              TextField(controller: issueC, decoration: const InputDecoration(labelText: 'جلد / شمارہ نمبر')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('منسوخ')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('شمارہ بنائیں')),
        ],
      ),
    );
    if (ok != true) return;
    final p = clonePaper(base);
    p.title = nameC.text.trim().isEmpty ? base.title : nameC.text.trim();
    p.m.date = dateC.text.trim();
    p.m.day = dayC.text.trim();
    p.m.issue = issueC.text.trim();
    await ensureFonts(p);
    await saveProject(p, dir: 'issues');
    if (!mounted) return;
    await _openEditor(p, 'issues');
  }

  Future<void> _openIssue(String id) async {
    final p = await loadProject(id, dir: 'issues');
    if (p == null) {
      if (mounted) toast(context, 'شمارہ کھل نہیں سکا');
      return;
    }
    await ensureFonts(p);
    if (!mounted) return;
    await _openEditor(p, 'issues');
  }

  // ---------------- فہرستیں ----------------
  bool _match(String t) => q.isEmpty || t.contains(q);

  List<Map<String, dynamic>> _sorted(List<Map<String, dynamic>> l, {String prefix = ''}) {
    final r = l.where((m) => _match('${m['title'] ?? ''}')).toList();
    r.sort((a, b) {
      final fa = favs.contains('$prefix${a['id']}') ? 0 : 1;
      final fb = favs.contains('$prefix${b['id']}') ? 0 : 1;
      if (fa != fb) return fa - fb;
      if (byName) return '${a['title']}'.compareTo('${b['title']}');
      return ((b['updated'] ?? 0) as num).compareTo((a['updated'] ?? 0) as num);
    });
    return r;
  }

  String _when(num ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms.toInt());
    return '${d.day}-${d.month}-${d.year}';
  }

  Widget _templatesTab() {
    final idx = [
      for (var k = 0; k < kEditionNames.length; k++)
        if (_match(kEditionNames[k])) k
    ];
    idx.sort((a, b) {
      final fa = favs.contains('t$a') ? 0 : 1;
      final fb = favs.contains('t$b') ? 0 : 1;
      if (fa != fb) return fa - fb;
      final va = a >= 31 ? 0 : 1;
      final vb = b >= 31 ? 0 : 1;
      if (va != vb) return va - vb;
      return a - b;
    });
    return ListView(
      padding: const EdgeInsets.all(10),
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: Text('اصل ٹیمپلیٹ کبھی نہیں بدلتا۔ چننے پر اس کی نئی کاپی بنتی ہے اور کاپی میں تبدیلی ہوتی ہے۔'),
        ),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 0.58,
          children: [
            for (final k in idx)
              Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => _useTemplate(k),
                  child: Column(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: SizedBox.expand(
                            child: CustomPaint(
                                painter: _MiniPainter(_sample(k))),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          '${k + 1}۔ ${shortEditionName(k)}',
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            icon: Icon(
                                favs.contains('t$k')
                                    ? Icons.star
                                    : Icons.star_border,
                                color: Colors.amber[800]),
                            onPressed: () => _toggleFav('t$k'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _designsTab() {
    final l = _sorted(designs, prefix: 'd');
    return ListView(
      padding: const EdgeInsets.all(10),
      children: [
        FilledButton.icon(
          onPressed: _saveFromProject,
          icon: const Icon(Icons.bookmark_add),
          label: const Text('نیا ڈیزائن محفوظ کریں (اپنے اخبار سے)'),
        ),
        const SizedBox(height: 4),
        const Text('ایڈیٹر میں اوپر والے "بک مارک" بٹن سے بھی ڈیزائن محفوظ ہوتا ہے۔'),
        const SizedBox(height: 8),
        if (l.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('ابھی کوئی ڈیزائن محفوظ نہیں')),
          ),
        for (final m in l)
          Card(
            child: ListTile(
              leading: const CircleAvatar(
                  backgroundColor: kGreen,
                  child: Icon(Icons.dashboard_customize, color: Colors.white)),
              title: Text('${m['title']}'),
              subtitle: Text('${m['pages']} صفحات — ${_when((m['updated'] ?? 0) as num)}'),
              onTap: () => _newIssue(designId: m['id'] as String),
              trailing: PopupMenuButton<String>(
                onSelected: (v) async {
                  final id = m['id'] as String;
                  if (v == 'fav') _toggleFav('d$id');
                  if (v == 'issue') _newIssue(designId: id);
                  if (v == 'edit') _editDesign(id);
                  if (v == 'prev') {
                    final p = await loadProject(id, dir: 'designs');
                    if (p != null) _preview(p);
                  }
                  if (v == 'ren') _rename(id, 'designs', '${m['title']}');
                  if (v == 'dup') _dup(id, 'designs');
                  if (v == 'del') _del(id, 'designs', '${m['title']}');
                },
                itemBuilder: (c) => [
                  PopupMenuItem(value: 'issue', child: const Text('اس سے نیا اخبار/شمارہ بنائیں')),
                  PopupMenuItem(value: 'edit', child: const Text('ڈیزائن میں ترمیم')),
                  PopupMenuItem(value: 'prev', child: const Text('پری ویو')),
                  PopupMenuItem(
                      value: 'fav',
                      child: Text(favs.contains('d${m['id']}') ? 'پسندیدہ سے ہٹائیں' : 'پسندیدہ میں شامل کریں')),
                  PopupMenuItem(value: 'ren', child: const Text('نام تبدیل کریں')),
                  PopupMenuItem(value: 'dup', child: const Text('نقل بنائیں')),
                  PopupMenuItem(value: 'del', child: const Text('حذف کریں')),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _issuesTab() {
    final l = _sorted(issues);
    return ListView(
      padding: const EdgeInsets.all(10),
      children: [
        FilledButton.icon(
          onPressed: () => _newIssue(),
          icon: const Icon(Icons.add),
          label: const Text('نیا شمارہ بنائیں (محفوظ ڈیزائن سے)'),
        ),
        const SizedBox(height: 8),
        if (l.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('ابھی کوئی شمارہ نہیں')),
          ),
        for (final m in l)
          Card(
            child: ListTile(
              leading: const CircleAvatar(
                  backgroundColor: kGreen,
                  child: Icon(Icons.newspaper, color: Colors.white)),
              title: Text('${m['title']}'),
              subtitle: Text('${m['date'] ?? ''}   ${m['issue'] ?? ''}   (${m['pages']} صفحات)'),
              onTap: () => _openIssue(m['id'] as String),
              trailing: PopupMenuButton<String>(
                onSelected: (v) {
                  final id = m['id'] as String;
                  if (v == 'open') _openIssue(id);
                  if (v == 'ren') _rename(id, 'issues', '${m['title']}');
                  if (v == 'dup') _dup(id, 'issues');
                  if (v == 'del') _del(id, 'issues', '${m['title']}');
                },
                itemBuilder: (c) => [
                  PopupMenuItem(value: 'open', child: const Text('کھولیں / PDF بنائیں')),
                  PopupMenuItem(value: 'ren', child: const Text('نام تبدیل کریں')),
                  PopupMenuItem(value: 'dup', child: const Text('نقل بنائیں')),
                  PopupMenuItem(value: 'del', child: const Text('حذف کریں')),
                ],
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      initialIndex: widget.initialTab,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('میری اخباری لائبریری'),
          actions: [
            IconButton(
              tooltip: byName ? 'تاریخ کے حساب سے' : 'نام کے حساب سے',
              icon: Icon(byName ? Icons.sort_by_alpha : Icons.schedule),
              onPressed: () => setState(() => byName = !byName),
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'اصل ٹیمپلیٹس'),
              Tab(text: 'میرے محفوظ ڈیزائن'),
              Tab(text: 'آج کے اور سابقہ شمارے'),
            ],
          ),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'نام سے تلاش کریں',
                ),
                onChanged: (v) => setState(() => q = v.trim()),
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [_templatesTab(), _designsTab(), _issuesTab()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ===========================================================================
//  پبلشنگ ٹولز (مرحلہ 1): تلاش و تبدیلی، گنتی، علامات، اسٹائل شیٹ
//  یہ حصہ الگ ہے۔ ایڈیٹر صرف اس کے فنکشنز کو بلاتا ہے۔
// ===========================================================================

// ------------------------------ تلاش و تبدیلی ------------------------------

Iterable<Block> _allBlocks(Paper p) sync* {
  for (final pg in p.pages) {
    for (final r in pg.rows) {
      for (final b in r.blocks) {
        yield b;
      }
    }
  }
}

int _countIn(String text, String what) {
  if (what.isEmpty) return 0;
  var n = 0;
  var i = 0;
  while (true) {
    final k = text.indexOf(what, i);
    if (k < 0) break;
    n++;
    i = k + what.length;
  }
  return n;
}

int countOccurrences(Paper p, String what) {
  var n = _countIn(p.m.name, what) + _countIn(p.m.tagline, what);
  for (final b in _allBlocks(p)) {
    n += _countIn(b.headline, what) +
        _countIn(b.subhead, what) +
        _countIn(b.body, what) +
        _countIn(b.caption, what) +
        _countIn(b.byline, what);
  }
  return n;
}

int replaceAllText(Paper p, String what, String with_) {
  if (what.isEmpty) return 0;
  final n = countOccurrences(p, what);
  p.m.name = p.m.name.replaceAll(what, with_);
  p.m.tagline = p.m.tagline.replaceAll(what, with_);
  for (final b in _allBlocks(p)) {
    b.headline = b.headline.replaceAll(what, with_);
    b.subhead = b.subhead.replaceAll(what, with_);
    b.body = b.body.replaceAll(what, with_);
    b.caption = b.caption.replaceAll(what, with_);
    b.byline = b.byline.replaceAll(what, with_);
  }
  return n;
}

Future<bool> showFindReplace(BuildContext context, Paper p) async {
  final f = TextEditingController();
  final r = TextEditingController();
  var info = '';
  var changed = false;
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => AlertDialog(
        title: const Text('لفظ تلاش کریں / تبدیل کریں'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: f,
                decoration: const InputDecoration(labelText: 'تلاش کا لفظ'),
              ),
              TextField(
                controller: r,
                decoration: const InputDecoration(labelText: 'اس کی جگہ لکھیں'),
              ),
              const SizedBox(height: 10),
              Text(info),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('بند کریں'),
          ),
          OutlinedButton(
            onPressed: () {
              final n = countOccurrences(p, f.text);
              setS(() => info = f.text.isEmpty
                  ? 'پہلے تلاش کا لفظ لکھیں'
                  : 'پورے اخبار میں $n جگہ ملا');
            },
            child: const Text('تلاش کریں'),
          ),
          FilledButton(
            onPressed: () {
              if (f.text.isEmpty) {
                setS(() => info = 'پہلے تلاش کا لفظ لکھیں');
                return;
              }
              final n = replaceAllText(p, f.text, r.text);
              if (n > 0) changed = true;
              setS(() => info = '$n جگہ تبدیل ہوا');
            },
            child: const Text('سب تبدیل کریں'),
          ),
        ],
      ),
    ),
  );
  return changed;
}

// --------------------------------- گنتی ---------------------------------

void showStats(BuildContext context, Paper p) {
  var words = 0, chars = 0, paras = 0, news = 0, photos = 0;
  for (final b in _allBlocks(p)) {
    final all = '${b.headline} ${b.subhead} ${b.body} ${b.caption} ${b.byline}';
    words += all.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    chars += all.replaceAll(RegExp(r'\s'), '').length;
    paras += b.body.split('\n').where((l) => l.trim().isNotEmpty).length;
    if (b.headline.trim().isNotEmpty || b.body.trim().isNotEmpty) news++;
    if (b.photo) photos++;
  }
  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('اخبار کی گنتی'),
      content: Text(
        'صفحات: ${p.pages.length}\n'
        'خبریں/خانے: $news\n'
        'تصاویر کی جگہیں: $photos\n'
        'الفاظ: $words\n'
        'حروف (بغیر خالی جگہ): $chars\n'
        'پیراگراف: $paras',
        style: const TextStyle(height: 1.8, fontSize: 16),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('ٹھیک ہے')),
      ],
    ),
  );
}

// ------------------------------ علامات کی گیلری ------------------------------

const List<List<String>> kSymbolGroups = [
  ['اسلامی', '﷽ ﷺ ﷻ ؓ ؒ ؑ ۝ ۞ ۩ ؏ ۚ ۖ ۗ ۘ ۙ ۛ ۜ'],
  ['اعراب', 'َ ُ ِ ً ٌ ٍ ّ ْ ٰ ٖ ٗ ٘ ٓ ٔ ٕ'],
  ['اردو علامات', '۔ ، ؛ ؟ ٪ ٫ ٬ « » ‹ › “ ” ‘ ’ … — –'],
  ['اردو اعداد', '۰ ۱ ۲ ۳ ۴ ۵ ۶ ۷ ۸ ۹'],
  ['عربی اعداد', '٠ ١ ٢ ٣ ٤ ٥ ٦ ٧ ٨ ٩'],
  ['نشانات', '★ ☆ ● ○ ◆ ◇ ■ □ ▲ ▼ ◄ ► ✔ ✘ ❖ ✦ ❁ ❂ ✿ ☎ ✉ ☑'],
  ['تیر', '← → ↑ ↓ ↔ ⇐ ⇒ ⇑ ⇓ ➜ ➤'],
  ['ریاضی', '+ − × ÷ = ≠ ≈ ≤ ≥ % ‰ ° √ ∞ π ∑'],
];

void showSymbolGallery(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.7),
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            const Text('علامات کی گیلری',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const Text('علامت پر ٹیپ کریں تو کاپی ہو جائے گی۔ پھر خبر کے خانے میں پیسٹ کریں۔'),
            for (final g in kSymbolGroups) ...[
              const SizedBox(height: 10),
              Text(g[0], style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final s in g[1].split(' '))
                    if (s.isNotEmpty)
                      InkWell(
                        onTap: () async {
                          await Clipboard.setData(ClipboardData(text: s));
                          if (ctx.mounted) toast(ctx, 'کاپی ہو گیا: $s');
                        },
                        child: Container(
                          width: 46,
                          height: 46,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.black26),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(s, style: const TextStyle(fontSize: 24)),
                        ),
                      ),
                ],
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

// ------------------------------- اسٹائل شیٹ -------------------------------

Map<String, dynamic> styleOf(Block b) => {
      'headSize': b.headSize,
      'bodySize': b.bodySize,
      'lineH': b.lineH,
      'headBold': b.headBold,
      'bodyBold': b.bodyBold,
      'headAlign': b.headAlign,
      'bodyAlign': b.bodyAlign,
      'dark': b.dark,
      'boxed': b.boxed,
      'color': b.color.value,
      'borderColor': b.borderColor.value,
      'borderW': b.borderW,
      'headFont': b.headFont,
      'bodyFont': b.bodyFont,
      'headColor': b.headColor?.value,
      'textColor': b.textColor?.value,
    };

void applyStyleTo(Block b, Map<String, dynamic> s) {
  double d(String k, double o) => (s[k] is num) ? (s[k] as num).toDouble() : o;
  int i(String k, int o) => (s[k] is num) ? (s[k] as num).toInt() : o;
  bool bo(String k, bool o) => (s[k] is bool) ? s[k] as bool : o;
  b.headSize = d('headSize', b.headSize);
  b.bodySize = d('bodySize', b.bodySize);
  b.lineH = d('lineH', b.lineH);
  b.headBold = bo('headBold', b.headBold);
  b.bodyBold = bo('bodyBold', b.bodyBold);
  b.headAlign = i('headAlign', b.headAlign);
  b.bodyAlign = i('bodyAlign', b.bodyAlign);
  b.dark = bo('dark', b.dark);
  b.boxed = bo('boxed', b.boxed);
  if (s['color'] is int) b.color = Color(s['color'] as int);
  if (s['borderColor'] is int) b.borderColor = Color(s['borderColor'] as int);
  b.borderW = d('borderW', b.borderW);
  b.headFont = i('headFont', b.headFont);
  b.bodyFont = i('bodyFont', b.bodyFont);
  b.headColor = s['headColor'] is int ? Color(s['headColor'] as int) : null;
  b.textColor = s['textColor'] is int ? Color(s['textColor'] as int) : null;
}

final List<Map<String, dynamic>> kBuiltInStyles = [
  {'name': 'مرکزی سرخی', 'headSize': 60.0, 'headBold': true, 'headAlign': 1, 'dark': false, 'bodySize': 13.0},
  {'name': 'ذیلی سرخی', 'headSize': 30.0, 'headBold': true, 'headAlign': 0, 'bodySize': 12.0},
  {'name': 'عام خبر', 'headSize': 22.0, 'headBold': true, 'bodySize': 12.0, 'lineH': 1.9, 'bodyAlign': 0},
  {'name': 'اخبار کا متن', 'headSize': 18.0, 'bodySize': 11.0, 'lineH': 1.8, 'bodyAlign': 0},
  {'name': 'اداریہ', 'headSize': 30.0, 'headBold': true, 'bodySize': 14.0, 'lineH': 2.0, 'bodyAlign': 0},
  {'name': 'سیاہ پٹی والی سرخی', 'headSize': 22.0, 'headBold': true, 'dark': true, 'color': 0xFF000000, 'headAlign': 1},
  {'name': 'قرآنی آیت', 'headSize': 28.0, 'headBold': false, 'bodySize': 20.0, 'lineH': 2.4, 'bodyAlign': 2, 'headAlign': 1},
  {'name': 'حدیث', 'headSize': 24.0, 'bodySize': 16.0, 'lineH': 2.2, 'bodyAlign': 2, 'headAlign': 1},
  {'name': 'فوٹ نوٹ', 'headSize': 12.0, 'bodySize': 9.0, 'lineH': 1.6, 'bodyAlign': 0},
];

Future<List<Map<String, dynamic>>> loadUserStyles() async {
  try {
    final d = await _sub('settings');
    final f = File('${d.path}/styles.json');
    if (!await f.exists()) return [];
    return (jsonDecode(await f.readAsString()) as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  } catch (_) {
    return [];
  }
}

Future<void> saveUserStyles(List<Map<String, dynamic>> l) async {
  final d = await _sub('settings');
  await File('${d.path}/styles.json').writeAsString(jsonEncode(l));
}

/// منتخب خبر کی ترتیب کو نام سے اسٹائل بنا کر محفوظ کرتا ہے
Future<void> saveStyleFromBlock(BuildContext context, Block b) async {
  final c = TextEditingController();
  final name = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('اسٹائل محفوظ کریں'),
      content: TextField(
        controller: c,
        decoration: const InputDecoration(labelText: 'اسٹائل کا نام'),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('منسوخ')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, c.text.trim()),
            child: const Text('محفوظ کریں')),
      ],
    ),
  );
  if (name == null || name.isEmpty) return;
  final l = await loadUserStyles();
  l.add({'name': name, ...styleOf(b)});
  await saveUserStyles(l);
  if (context.mounted) toast(context, 'اسٹائل "$name" محفوظ ہو گیا');
}

/// اسٹائل چن کر منتخب خبر پر لگاتا ہے؛ کامیاب ہو تو true
Future<bool> pickAndApplyStyle(BuildContext context, Block b) async {
  final user = await loadUserStyles();
  if (!context.mounted) return false;
  final all = [...kBuiltInStyles, ...user];
  final pick = await showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          const Padding(
            padding: EdgeInsets.all(14),
            child: Text('اسٹائل چنیں',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ),
          for (var i = 0; i < all.length; i++)
            ListTile(
              leading: Icon(i < kBuiltInStyles.length
                  ? Icons.style
                  : Icons.bookmark),
              title: Text('${all[i]['name']}'),
              subtitle: Text(
                  'سرخی ${((all[i]['headSize'] ?? 0) as num).round()}  متن ${((all[i]['bodySize'] ?? 0) as num).round()}'),
              onTap: () => Navigator.pop(ctx, i),
            ),
        ],
      ),
    ),
  );
  if (pick == null) return false;
  applyStyleTo(b, all[pick]);
  return true;
}

// ===========================================================================
//  کتاب سازی اور حوالہ جات (مرحلہ 4): فہرست مضامین، فٹ نوٹ، کتاب کے صفحات
//  یہ حصہ الگ ہے۔ ایڈیٹر صرف ان فنکشنز کو بلاتا ہے۔
// ===========================================================================

const String kTocSection = 'فہرست مضامین';

NPage _fullPage(String section, Block b) => NPage(
      section: section,
      showMast: false,
      rows: [
        Band(flex: 10, blocks: [b])
      ],
    );

/// فہرست مضامین کا صفحہ بناتا ہے (پہلے سے موجود ہو تو اسی جگہ تازہ کرتا ہے)
/// واپسی: صفحے کا نمبر جہاں فہرست رکھی گئی
int buildToc(Paper p, int insertAt) {
  var at = p.pages.indexWhere((e) => e.section == kTocSection);
  final fresh = at < 0;
  if (fresh) {
    at = insertAt.clamp(0, p.pages.length).toInt();
  }
  final lines = <String>[];
  for (var i = 0; i < p.pages.length; i++) {
    if (!fresh && i == at) continue;
    // نئی فہرست کا صفحہ شامل ہونے کے بعد کا اصل صفحہ نمبر
    final shown = (fresh && i >= at) ? i + 2 : i + 1;
    final pg = p.pages[i];
    for (final r in pg.rows) {
      for (final b in r.blocks) {
        if (b.shape > 0 || b.fill) continue;
        final h = b.headline.trim();
        if (h.isEmpty || b.headSize < 20 || h.length > 70) continue;
        lines.add('$h  ...  صفحہ ${pageNoText(shown, p.pageNoStyle)}');
        if (lines.length >= 40) break;
      }
      if (lines.length >= 40) break;
    }
    if (lines.length >= 40) break;
  }
  final blk = Block(
    headline: kTocSection,
    body: lines.isEmpty
        ? 'ابھی کوئی سرخی نہیں ملی۔ خبروں کی سرخیاں لکھ کر دوبارہ فہرست بنائیں۔'
        : lines.join('\n'),
    span: p.cols,
    bodyCols: 1,
    headSize: 38,
    headAlign: 1,
    bodySize: 17,
    lineH: 2.2,
    dark: true,
    color: const Color(0xFF1B5E20),
  );
  final page = _fullPage(kTocSection, blk);
  if (fresh) {
    p.pages.insert(at, page);
  } else {
    p.pages[at] = page;
  }
  return at;
}

/// فٹ نوٹ کا خانہ (چھوٹا متن، اوپر عنوان)
Block newFootnote(int span) => Block(
      headline: 'حواشی',
      body: '۱۔ پہلا حوالہ یا وضاحت یہاں لکھیں۔\n۲۔ دوسرا حوالہ یہاں لکھیں۔',
      span: span,
      bodyCols: 1,
      headSize: 12,
      bodySize: 10,
      lineH: 1.7,
      boxed: false,
      headAlign: 0,
    );

const List<String> kBookPageNames = [
  'سرورق',
  'اندرونی ٹائٹل پیج',
  'انتساب',
  'پیش لفظ',
  'نیا باب',
  'حواشی (Endnotes) کا صفحہ',
  'بیک کور',
];

NPage bookPage(int kind, int cols, int chapterNo) {
  switch (kind) {
    case 0:
      return _fullPage(
        'سرورق',
        Block(
          headline: 'کتاب کا عنوان',
          subhead: 'ذیلی عنوان',
          byline: 'مصنف کا نام',
          body: '',
          span: cols,
          bodyCols: 1,
          headSize: 80,
          headAlign: 1,
          dark: true,
          color: const Color(0xFF0D47A1),
          boxed: true,
          borderW: 6,
        ),
      );
    case 1:
      return _fullPage(
        'اندرونی ٹائٹل',
        Block(
          headline: 'کتاب کا عنوان',
          subhead: 'مصنف کا نام',
          body: 'ناشر کا نام\nسالِ اشاعت\nجملہ حقوق بحق مصنف محفوظ ہیں',
          span: cols,
          bodyCols: 1,
          headSize: 56,
          headAlign: 1,
          bodySize: 18,
          bodyAlign: 2,
          lineH: 2.4,
        ),
      );
    case 2:
      return _fullPage(
        'انتساب',
        Block(
          headline: 'انتساب',
          body: 'یہ کتاب ان کے نام جن کی دعاؤں نے راستہ دکھایا۔',
          span: cols,
          bodyCols: 1,
          headSize: 44,
          headAlign: 1,
          bodySize: 22,
          bodyAlign: 2,
          lineH: 2.6,
        ),
      );
    case 3:
      return _fullPage(
        'پیش لفظ',
        Block(
          headline: 'پیش لفظ',
          body: filler(30),
          span: cols,
          bodyCols: 2,
          headSize: 40,
          headAlign: 1,
          bodySize: 15,
          lineH: 2.1,
          bodyAlign: 0,
        ),
      );
    case 4:
      return _fullPage(
        'باب $chapterNo',
        Block(
          headline: 'باب $chapterNo: باب کا عنوان',
          body: filler(40),
          span: cols,
          bodyCols: 2,
          headSize: 36,
          headAlign: 1,
          dark: true,
          color: const Color(0xFF1B5E20),
          bodySize: 15,
          lineH: 2.1,
          bodyAlign: 0,
        ),
      );
    case 5:
      return _fullPage(
        'حواشی',
        Block(
          headline: 'حواشی',
          body: '۱۔ پہلا حوالہ\n۲۔ دوسرا حوالہ\n۳۔ تیسرا حوالہ',
          span: cols,
          bodyCols: 1,
          headSize: 36,
          headAlign: 1,
          bodySize: 14,
          lineH: 2.0,
        ),
      );
    default:
      return _fullPage(
        'بیک کور',
        Block(
          headline: 'کتاب کے بارے میں',
          body: 'کتاب کا مختصر تعارف، مصنف کا تعارف اور رابطے کی تفصیل یہاں لکھیں۔',
          span: cols,
          bodyCols: 1,
          headSize: 36,
          headAlign: 1,
          bodySize: 16,
          bodyAlign: 2,
          dark: true,
          color: const Color(0xFF263238),
          lineH: 2.2,
        ),
      );
  }
}

// ===========================================================================
//  حقیقت کا احساس (مرحلہ 6): نمونہ خبریں، نمونہ تصاویر، اخبار کے نام کی تجاویز
//  تمام عبارتیں عمومی اور فرضی ہیں۔ کسی حقیقی شخص یا واقعے سے تعلق نہیں۔
// ===========================================================================

const List<String> kSampleHeads = [
  'شہر میں نئے ترقیاتی منصوبے کا باقاعدہ آغاز',
  'بجلی کی بلا تعطل فراہمی کے لیے اقدامات تیز',
  'تعلیمی اداروں میں نیا نصاب اگلے ماہ سے نافذ',
  'موسم سرد، کئی علاقوں میں دھند کا راج',
  'کسانوں کے لیے آسان قرضوں کی نئی اسکیم',
  'مہنگائی میں کمی کے لیے بازاروں پر کڑی نظر',
  'صحت مراکز میں مفت ادویات کی فراہمی بڑھانے کا فیصلہ',
  'نوجوانوں کے لیے ہنر مندی کے مفت کورسز شروع',
  'ٹریفک کے نظام میں بہتری، نئے اشارے نصب',
  'کھیلوں کے مقابلے کل سے شروع، تیاریاں مکمل',
  'پانی کی قلت پر قابو پانے کے لیے مشترکہ لائحہ عمل',
  'سڑکوں کی مرمت کا کام دن رات جاری',
  'بازاروں میں رمضان سے پہلے قیمتوں کا جائزہ',
  'زرعی پیداوار میں اضافے کی نوید',
  'صفائی مہم میں شہریوں کی بھرپور شرکت',
  'نئے اسپتال کی عمارت کا افتتاح آج',
  'کاروباری برادری کا ٹیکس نظام میں آسانی کا مطالبہ',
  'طلبہ کے لیے وظائف کا اعلان، درخواستیں طلب',
  'ثقافتی میلہ: ہزاروں شہریوں کی شرکت',
  'بارشوں کا نیا سلسلہ، نشیبی علاقوں میں الرٹ',
  'مقامی صنعت کو فروغ دینے کے لیے نئی پالیسی',
  'قومی کرکٹ ٹیم کی تیاریاں آخری مراحل میں',
  'ماحول دوست شجرکاری مہم کا آغاز',
  'ریلوے کے نئے شیڈول کا اعلان',
  'کتب میلے میں پڑھنے والوں کا ہجوم',
  'ڈیجیٹل سہولیات سے عوامی خدمت میں آسانی',
  'گیس کی فراہمی کا نظام بہتر بنانے کا اعلان',
  'تاجروں اور حکام کے درمیان اہم ملاقات',
  'بچوں کے لیے ٹیکہ مہم کا دوسرا مرحلہ',
  'ہفتہ وار منڈی میں اشیا کے نرخ مستحکم',
];

const List<String> kSampleBodies = [
  'ذرائع کے مطابق منصوبے پر کام آئندہ ہفتے سے باقاعدہ طور پر شروع کر دیا جائے گا۔ متعلقہ حکام نے بتایا کہ تمام ضروری مراحل مکمل ہو چکے ہیں اور مقررہ مدت میں تکمیل کا ہدف رکھا گیا ہے۔ شہریوں نے اس فیصلے کا خیر مقدم کیا ہے۔',
  'اجلاس میں فیصلہ کیا گیا کہ عوامی مسائل کے حل کے لیے مشترکہ کمیٹی تشکیل دی جائے گی۔ کمیٹی ہر پندرہ دن بعد اپنی رپورٹ پیش کرے گی۔ اس سلسلے میں تمام محکموں کو ہدایات جاری کر دی گئی ہیں۔',
  'ماہرین کا کہنا ہے کہ اس اقدام سے آنے والے مہینوں میں نمایاں بہتری آئے گی۔ مقامی افراد نے امید ظاہر کی ہے کہ وعدے جلد عملی شکل اختیار کریں گے اور ان کی مشکلات میں کمی آئے گی۔',
  'تقریب سے خطاب کرتے ہوئے مقررین نے کہا کہ تعلیم اور ہنر ہی ترقی کی اصل کنجی ہیں۔ انہوں نے نوجوانوں پر زور دیا کہ وہ محنت اور لگن کے ساتھ آگے بڑھیں۔ آخر میں شرکا میں اسناد تقسیم کی گئیں۔',
  'محکمہ موسمیات کے مطابق آئندہ دو روز کے دوران درجہ حرارت میں کمی کا امکان ہے۔ شہریوں کو مشورہ دیا گیا ہے کہ سفر کے دوران احتیاط کریں اور غیر ضروری سفر سے گریز کریں۔',
  'دکانداروں کا کہنا ہے کہ مال کی ترسیل بہتر ہونے سے نرخ مستحکم ہوئے ہیں۔ انتظامیہ نے خبردار کیا ہے کہ ذخیرہ اندوزی کرنے والوں کے خلاف سخت کارروائی کی جائے گی۔',
  'منتظمین نے بتایا کہ مقابلوں میں مختلف شہروں سے کھلاڑی شریک ہوں گے۔ فاتح ٹیم کو ٹرافی اور نقد انعام دیا جائے گا۔ شائقین کے لیے خصوصی انتظامات بھی کیے گئے ہیں۔',
  'ترجمان کے مطابق شکایات کے فوری ازالے کے لیے خصوصی ہیلپ لائن قائم کر دی گئی ہے۔ شہری کسی بھی وقت اپنی شکایت درج کروا سکتے ہیں۔ ہر شکایت پر کارروائی کی رپورٹ بھی فراہم کی جائے گی۔',
  'سروے رپورٹ کے مطابق گزشتہ برس کے مقابلے میں اس شعبے میں واضح اضافہ ریکارڈ کیا گیا ہے۔ ماہرین نے سفارش کی ہے کہ آئندہ منصوبہ بندی میں مقامی ضروریات کو مدنظر رکھا جائے۔',
  'اس موقع پر شرکا نے مطالبہ کیا کہ بنیادی سہولیات کی فراہمی کو یقینی بنایا جائے۔ انتظامیہ نے یقین دہانی کرائی کہ تمام جائز مطالبات پر غور کر کے جلد فیصلہ کیا جائے گا۔',
  'سماجی تنظیموں نے مل کر ضرورت مند خاندانوں میں راشن تقسیم کیا۔ رضاکاروں نے بتایا کہ یہ سلسلہ پورے مہینے جاری رہے گا اور مزید علاقوں تک پھیلایا جائے گا۔',
  'ادارے کے سربراہ نے کہا کہ معیار پر کسی قسم کا سمجھوتہ نہیں کیا جائے گا۔ عملے کو تربیت دی جا رہی ہے تاکہ عوام کو بہتر خدمات فراہم کی جا سکیں۔',
];

const List<String> kSampleCaptions = [
  'تقریب کا ایک منظر',
  'شہری کام کا جائزہ لیتے ہوئے',
  'اجلاس کے دوران شرکا',
  'شہر کا ایک مصروف چوراہا',
  'نمائش میں رکھی گئی اشیا',
  'کھلاڑی مقابلے کے دوران',
  'افتتاحی تقریب کے مہمان',
  'بچے سبق یاد کرتے ہوئے',
];

bool _isDefaultBody(String s) => s.startsWith(kFiller.substring(0, 24));

/// ڈیفالٹ سرخیوں/متن کو مختلف حقیقت نما نمونہ خبروں سے بدلتا ہے
/// (صارف کی لکھی ہوئی چیز کو نہیں چھیڑتا)
void fillRealistic(Paper p) {
  var hi = 0, bi = 0, ci = 0;
  var tagged = false;
  for (final pg in p.pages) {
    for (final r in pg.rows) {
      for (final b in r.blocks) {
        if (b.shape > 0 || b.tbl.isNotEmpty || b.fill) continue;
        if (!tagged && b.headSize >= 60 && b.tag.isEmpty) {
          b.tag = 'اہم خبر';
          tagged = true;
        }
        if (b.headline == 'خبر کی سرخی یہاں لکھیں') {
          b.headline = kSampleHeads[hi % kSampleHeads.length];
          hi++;
        }
        if (_isDefaultBody(b.body)) {
          final target = (b.body.length * 0.9).round();
          final sb = StringBuffer();
          var n = 0;
          while (sb.length < target && n < 8) {
            if (sb.isNotEmpty) sb.write(' ');
            sb.write(kSampleBodies[bi % kSampleBodies.length]);
            bi++;
            n++;
          }
          b.body = sb.toString();
        }
        if (b.photo && b.caption == 'تصویر کا عنوان') {
          b.caption = kSampleCaptions[ci % kSampleCaptions.length];
          ci++;
        }
      }
    }
  }
}

// ----------------------------- نمونہ تصویر -----------------------------

/// خالی تصویر کی جگہ پر منظر نما نمونہ (صرف ایڈیٹر میں؛ ایکسپورٹ میں نہیں)
class SamplePhotoPainter extends CustomPainter {
  SamplePhotoPainter(this.seed);
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final k = seed.abs() % 4;
    const skies = [
      [Color(0xFF90CAF9), Color(0xFFE3F2FD)],
      [Color(0xFFFFCC80), Color(0xFFFFF3E0)],
      [Color(0xFFB0BEC5), Color(0xFFECEFF1)],
      [Color(0xFF80CBC4), Color(0xFFE0F2F1)],
    ];
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: skies[k],
        ).createShader(rect),
    );
    canvas.drawCircle(Offset(size.width * (0.2 + 0.15 * k), size.height * 0.25),
        size.shortestSide * 0.1, Paint()..color = Colors.white70);
    final ground = Path()
      ..moveTo(0, size.height * 0.72)
      ..quadraticBezierTo(size.width * 0.3, size.height * 0.55,
          size.width * 0.6, size.height * 0.7)
      ..quadraticBezierTo(size.width * 0.85, size.height * 0.8, size.width,
          size.height * 0.65)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(ground, Paint()..color = const Color(0xFF78909C));
    // عمارتیں
    final bp = Paint()..color = const Color(0xFF546E7A);
    var x = size.width * 0.08;
    for (var i = 0; i < 5; i++) {
      final w = size.width * (0.08 + 0.02 * ((seed + i) % 3));
      final h = size.height * (0.18 + 0.07 * ((seed + i * 3) % 4));
      canvas.drawRect(
          Rect.fromLTWH(x, size.height * 0.78 - h, w, h), bp);
      x += w + size.width * 0.06;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

Widget samplePhoto(int seed, {double icon = 34}) {
  return Stack(
    fit: StackFit.expand,
    children: [
      CustomPaint(painter: SamplePhotoPainter(seed)),
      Center(
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: const BoxDecoration(
              color: Colors.black38, shape: BoxShape.circle),
          child: Icon(Icons.add_a_photo, size: icon, color: Colors.white),
        ),
      ),
    ],
  );
}

// ------------------------- اخبار کے نام کی تجاویز -------------------------

const List<List<String>> kNameIdeas = [
  ['راہگیر ٹائمز', 'حق اور سچ کی آواز'],
  ['صبحِ نو', 'نئے دن کی نئی خبر'],
  ['آج کی آواز', 'عوام کی ترجمان'],
  ['پیامِ وطن', 'خبر جو آپ تک پہنچے'],
  ['عوامی نقطہ', 'ہر خبر آپ کی نظر میں'],
  ['شہرِ خبر', 'آپ کے شہر کی خبریں'],
  ['نوائے سحر', 'ہر صبح ایک نئی خبر'],
  ['سچ کی صدا', 'جو دیکھا وہی لکھا'],
  ['خبرِ حاضر', 'لمحہ بہ لمحہ باخبر'],
  ['دھرتی ٹائمز', 'مٹی کی خوشبو، خبر کی زبان'],
  ['اُجالا', 'روشنی کی طرف ایک قدم'],
  ['قلم و قرطاس', 'علم، ادب اور خبر'],
  ['آئینہ', 'جیسا ہے ویسا دکھائیں'],
  ['ندائے حق', 'سچ کا ساتھ'],
  ['ہمارا شہر', 'ہماری بات، ہماری خبر'],
  ['روزنامہ مشعل', 'روشنی بانٹتے چلو'],
];

Future<List<String>?> showNameIdeas(BuildContext context) {
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.7),
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.all(14),
              child: Text('اخبار کے نام کی تجاویز',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ),
            for (final n in kNameIdeas)
              ListTile(
                leading: const Icon(Icons.auto_awesome),
                title: Text(n[0],
                    style: fontStyle(
                        0, 22, FontWeight.bold, Colors.black87, 1.9)),
                subtitle: Text(n[1]),
                onTap: () => Navigator.pop(ctx, n),
              ),
          ],
        ),
      ),
    ),
  );
}

// ===========================================================================
//  مرحلہ 7: ٹیمپلیٹ تصویر دیکھ کر چننا، چھوٹے نام، ہجری تاریخ
// ===========================================================================

const List<String> _hijriMonths = [
  'محرم', 'صفر', 'ربیع الاول', 'ربیع الثانی', 'جمادی الاول', 'جمادی الثانی',
  'رجب', 'شعبان', 'رمضان', 'شوال', 'ذوالقعدہ', 'ذوالحجہ',
];

/// تقریبی ہجری تاریخ (چاند دیکھنے کی وجہ سے ایک دن کا فرق ممکن ہے)
String hijriToday([DateTime? t]) {
  final n = t ?? DateTime.now();
  final a = (14 - n.month) ~/ 12;
  final yy = n.year + 4800 - a;
  final mm = n.month + 12 * a - 3;
  final jd = n.day +
      (153 * mm + 2) ~/ 5 +
      365 * yy +
      yy ~/ 4 -
      yy ~/ 100 +
      yy ~/ 400 -
      32045;
  var l = jd - 1948440 + 10632;
  final nn = (l - 1) ~/ 10631;
  l = l - 10631 * nn + 354;
  final j = ((10985 - l) ~/ 5316) * ((50 * l) ~/ 17719) +
      (l ~/ 5670) * ((43 * l) ~/ 15238);
  l = l -
      ((30 - j) ~/ 15) * ((17719 * j) ~/ 50) -
      (j ~/ 16) * ((15238 * j) ~/ 43) +
      29;
  final m = (24 * l) ~/ 709;
  final d = l - (709 * m) ~/ 24;
  final y = 30 * nn + j - 30;
  final mi = (m - 1).clamp(0, 11).toInt();
  return '$d ${_hijriMonths[mi]} $y ہجری';
}

/// ہر ٹیمپلیٹ کا آسان چھوٹا نام
String shortEditionName(int k) {
  const fixed = [
    'کلاسیکل اردو روزنامہ',
    'جدید پروفیشنل اخبار',
    'اداریاتی و تحقیقی',
    'سبز نام، سیاہ پٹیاں',
    'سبز نام، نیلی پٹیاں',
    'سیاہ و سفید',
    'سبز نام، گہری نیلی پٹیاں',
    'تصویری پہلا صفحہ',
    'اشتہار اور اہم خبریں',
    'سرخ پٹی اور تصاویر',
    'چھوٹی تصاویر، بڑی سرخی',
  ];
  if (k < fixed.length) return fixed[k];
  if (k >= 11 && k <= 30) {
    return '${_layNames[(k - 11) % 4]} — ${_palNames[(k - 11) ~/ 4]}';
  }
  if (k == 31) return 'VIP لاہور بروڈشیٹ';
  if (k == 32) return 'گھنا قومی روزنامہ';
  if (k >= 33 && k <= 52) {
    return '${_layNames[(k - 33) % 4]} — ${_morePalNames[(k - 33) ~/ 4]}';
  }
  return 'اخباری ڈیزائن';
}

final Map<int, Paper> _thumbCache = {};

Paper thumbPaper(int k) {
  return _thumbCache.putIfAbsent(k, () {
    final p = makePaper('نمونہ', null);
    applyEdition(p, k);
    return p;
  });
}

/// تصویری فہرست: صفحے کی شکل دیکھ کر ٹیمپلیٹ چنیں
Future<int?> pickEditionVisual(BuildContext context) {
  return Navigator.push<int>(
    context,
    MaterialPageRoute(builder: (_) => const _EditionPicker()),
  );
}

class _EditionPicker extends StatelessWidget {
  const _EditionPicker();

  @override
  Widget build(BuildContext context) {
    final n = kEditionNames.length;
    return Scaffold(
      appBar: AppBar(title: const Text('اخبار کا نمونہ چنیں')),
      body: GridView.builder(
        padding: const EdgeInsets.all(10),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 0.58,
        ),
        itemCount: n,
        itemBuilder: (ctx, k) {
          return Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => Navigator.pop(ctx, k),
              child: Column(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: SizedBox.expand(
                        child: CustomPaint(
                            painter: _MiniPainter(thumbPaper(k))),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
                    child: Text(
                      '${k + 1}۔ ${shortEditionName(k)}',
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
