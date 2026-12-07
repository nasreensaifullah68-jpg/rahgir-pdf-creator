import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

// ---------------------------------------------------------------------------
//  راہگیر پی ڈی ایف کری ایٹر  (ورژن 3)
//  اردو نیوز پیپر پبلشنگ: پروجیکٹ سیو، 6 کالم، خبروں کا ذخیرہ، آٹو لے آؤٹ،
//  پرنٹ PDF / سوشل میڈیا PDF / PNG / JPG، شیئرنگ، کتاب، پوسٹر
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

const List<String> kFontNames = [
  'نوٹو نستعلیق اردو',
  'نوٹو نسخ عربی',
  'امیری',
  'لطیف',
];

int gBodyFont = 0;

TextStyle fontStyle(int idx, double size, FontWeight w, Color c, double h) {
  switch (idx) {
    case 1:
      return GoogleFonts.notoNaskhArabic(
          fontSize: size, fontWeight: w, color: c, height: h);
    case 2:
      return GoogleFonts.amiri(
          fontSize: size, fontWeight: w, color: c, height: h);
    case 3:
      return GoogleFonts.lateef(
          fontSize: size, fontWeight: w, color: c, height: h);
    default:
      return GoogleFonts.notoNastaliqUrdu(
          fontSize: size, fontWeight: w, color: c, height: h);
  }
}

TextStyle nast(double size,
    {bool bold = false,
    Color color = Colors.black,
    double height = 1.9,
    int? font}) {
  final f = font ?? gBodyFont;
  final h = f == 0 ? height : height * 0.72;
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
  nast(12);
  nast(12, bold: true);
  nast(12, font: p.m.font);
  nast(12, bold: true, font: p.m.font);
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
}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextField(
      controller: c,
      maxLines: lines,
      minLines: lines == 1 ? 1 : 2,
      keyboardType: type,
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

Widget colorRow(String label, Color current, ValueChanged<Color> onPick,
    {List<Color> colors = kPalette}) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Text(label),
        const SizedBox(width: 10),
        for (final c in colors)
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
  });

  String name, tagline, day, date, issue, price, editor, city, address, phone;
  Color color;
  int font;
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
  });

  String headline, subhead, body, caption, byline;
  int span, bodyCols;
  double headSize, bodySize, lineH;
  bool headBold, bodyBold, dark, boxed, photo, fill;
  int headAlign; // 0 دائیں، 1 درمیان، 2 بائیں
  int bodyAlign; // 0 برابر، 1 دائیں، 2 درمیان، 3 بائیں
  Color color, bg;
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
        lineH: lineH,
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
    this.updated = 0,
  }) : news = news ?? [];

  String id, title;
  Mast m;
  List<NPage> pages;
  List<NewsItem> news;
  int cols;
  double margin, gap, customW, customH;
  String sizeKey;
  bool landscape, pageNos;
  int bodyFont, updated;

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
        'updated': updated,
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

const List<String> kTemplateNames = [
  'پہلا صفحہ',
  'اندرونی خبروں کا صفحہ',
  'کالم / ادارتی صفحہ',
  'پورے صفحے کا اشتہار',
  'خالی صفحہ',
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
      nast(b.headSize, bold: b.headBold, height: 1.5),
      iw - 8,
      TextAlign.right,
    );
  }
  if (b.subhead.isNotEmpty) {
    h += _textH(
      b.subhead,
      nast(b.bodySize + 3, bold: true, height: 1.7),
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
                  nast(15, bold: true, height: 1.6),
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
          nast(b.bodySize, bold: b.bodyBold, height: b.lineH),
          cw,
          TextAlign.justify,
        ),
      );
    }
  }
  if (b.photo) {
    final photoMin = iw * 0.55 + (b.caption.isNotEmpty ? 26 : 0);
    if (b.body.isNotEmpty) {
      h += math.max(bodyH * 7 / 4, photoMin * 7 / 3);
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
  var sum = 0;
  for (final b in band.blocks) {
    sum += math.max(1, b.span);
  }
  var need = 0.0;
  for (final b in band.blocks) {
    final w = innerW * math.max(1, b.span) / sum;
    need = math.max(need, blockNeed(b, w, gap));
  }
  return need + 2;
}

double contentH(Paper p, bool mast) {
  final h = kPageW * paperRatio(p) - 2 * p.margin;
  final head = mast ? 150 + (p.m.tagline.isNotEmpty ? 30 : 0) + 8 : 46;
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
      var sumSpan = 0;
      for (final b in band.blocks) {
        sumSpan += math.max(1, b.span);
      }
      for (final b in band.blocks) {
        final w = innerW * math.max(1, b.span) / sumSpan;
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

Future<void> saveProject(Paper p) async {
  final d = await _sub('projects');
  p.updated = DateTime.now().millisecondsSinceEpoch;
  final text = await compute(_encodeJson, p.toJson());
  await File('${d.path}/${p.id}.json').writeAsString(text);
  await File('${d.path}/${p.id}.meta').writeAsString(jsonEncode({
    'id': p.id,
    'title': p.title,
    'updated': p.updated,
    'pages': p.pages.length,
    'news': p.news.length,
  }));
}

Future<List<Map<String, dynamic>>> listProjects() async {
  final d = await _sub('projects');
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

Future<Paper?> loadProject(String id) async {
  try {
    final d = await _sub('projects');
    final text = await File('${d.path}/$id.json').readAsString();
    final map = await compute(_decodeJson, text);
    return Paper.fromJson(map);
  } catch (_) {
    return null;
  }
}

Future<void> deleteProject(String id) async {
  final d = await _sub('projects');
  for (final ext in ['json', 'meta']) {
    final f = File('${d.path}/$id.$ext');
    if (await f.exists()) await f.delete();
  }
}

Future<Paper?> duplicateProject(String id) async {
  final p = await loadProject(id);
  if (p == null) return null;
  p.id = newId();
  p.title = '${p.title} (نقل)';
  await saveProject(p);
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
        blocks.add(
          Expanded(
            flex: blk.span < 1 ? 1 : blk.span,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onBlock(b, i),
              child: Container(
                decoration: BoxDecoration(
                  color: blk.bg,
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
          padding: EdgeInsets.all(paper.margin),
          child: Column(
            children: [
              pg.showMast ? _masthead() : _strip(pg),
              const SizedBox(height: 4),
              ...bands,
              if (paper.pageNos)
                SizedBox(
                  height: 24,
                  child: Center(
                    child: Text(
                      '${pageIndex + 1}',
                      style: nast(13, bold: true, height: 1.4),
                    ),
                  ),
                ),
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
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (m.logo != null) ...[
                                  Image.memory(
                                    m.logo!,
                                    height: 110,
                                    fit: BoxFit.contain,
                                    cacheHeight: 300,
                                  ),
                                  const SizedBox(width: 14),
                                ],
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      m.name,
                                      style: nast(72,
                                          bold: true,
                                          color: Colors.white,
                                          height: 1.5,
                                          font: m.font),
                                    ),
                                    if (m.city.isNotEmpty)
                                      Text(
                                        m.city,
                                        style: nast(18,
                                            bold: true,
                                            color: Colors.white,
                                            height: 1.5,
                                            font: m.font),
                                      ),
                                  ],
                                ),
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
    final tc = textColorFor(b);

    final kids = <Widget>[];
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
              color: b.dark ? Colors.white : tc,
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
            textAlign: headAlignOf(b.headAlign),
            style: nast(b.bodySize + 3, bold: true, color: tc, height: 1.7),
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
                  style: nast(15, bold: true, color: tc, height: 1.6),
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
        decoration: BoxDecoration(border: Border.all(width: 2.5, color: tc)),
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
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        cacheWidth: 1200,
      );
    } else if (export) {
      im = const SizedBox.shrink();
    } else {
      im = Container(
        color: const Color(0xFFE0E0E0),
        child: const Center(
          child: Icon(Icons.add_a_photo, size: 40, color: Colors.black38),
        ),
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
              style: nast(10.5, color: textColorFor(b), height: 1.8),
            ),
          ),
      ],
    );
  }

  Widget _bodyCols(Block b) {
    final n = b.bodyCols < 1 ? 1 : b.bodyCols;
    final parts = splitWords(b.body, n);
    final tc = textColorFor(b);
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
                  ),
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
        colorRow('ماسٹ ہیڈ کا رنگ', m.color, (c) {
          m.color = c;
          touch();
        }),
        chipsRow('ماسٹ ہیڈ کا فونٹ', kFontNames, m.font, (i) {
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
  late final TextEditingController customSize =
      TextEditingController(text: widget.block.headSize.round().toString());

  void touch() {
    widget.onChanged();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.block;
    const sizes = [12, 14, 16, 18, 20, 24, 28, 32, 36, 48];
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
          editField(sub, 'ذیلی سرخی / تعارف', (v) {
            b.subhead = v;
            widget.onChanged();
          }),
          editField(by, 'رپورٹر / کالم نگار / مصنف کا نام', (v) {
            b.byline = v;
            widget.onChanged();
          }),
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
          }, lines: 6),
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
          sliderRow('متن کے کالم', b.bodyCols.toDouble(), 1, 5, (v) {
            b.bodyCols = v.round();
            touch();
          }),
        ],
        sliderRow('خبر کتنے کالموں میں', b.span.toDouble(), 1,
            widget.cols.toDouble(), (v) {
          b.span = v.round();
          touch();
        }),
        sliderRow('پٹی کی اونچائی', widget.band.flex.toDouble(), 1, 100, (v) {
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
          colorRow('خانے کا پس منظر', b.bg, (c) {
            b.bg = c;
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
            editField(cap, 'تصویر کا کیپشن', (v) {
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
//  اسکرینیں: ہوم، اخبارات کی فہرست، پیش منظر، تصاویر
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
                  'نیا اخبار، محفوظ اخبارات، خبریں، PDF اور شیئر',
                  const ProjectsScreen(),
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

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({super.key});

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  List<Map<String, dynamic>> items = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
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
    final title = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('نیا اخبار'),
        content: TextField(
          controller: c,
          textDirection: TextDirection.rtl,
          decoration: const InputDecoration(
            labelText: 'اخبار کا نام (فائل کا نام)',
            border: OutlineInputBorder(),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('میرے اخبارات')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _new,
        icon: const Icon(Icons.add),
        label: const Text('نیا اخبار'),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : items.isEmpty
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
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
                  itemCount: items.length,
                  itemBuilder: (ctx, i) {
                    final it = items[i];
                    final id = it['id'] as String;
                    final title = (it['title'] ?? 'اخبار') as String;
                    return Card(
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: kGreen,
                          child: Icon(Icons.newspaper, color: Colors.white),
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
                            PopupMenuItem(value: 0, child: Text('کھولیں')),
                            PopupMenuItem(value: 1, child: Text('نقل بنائیں')),
                            PopupMenuItem(value: 2, child: Text('حذف کریں')),
                          ],
                        ),
                      ),
                    );
                  },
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

// ===========================================================================
//  اخبار ایڈیٹر اسکرین
// ===========================================================================

class NewspaperScreen extends StatefulWidget {
  const NewspaperScreen({super.key, required this.paper});

  final Paper paper;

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
  Timer? _auto;
  final GlobalKey pageKey = GlobalKey();
  final TransformationController tc = TransformationController();
  late final TextEditingController titleCtl =
      TextEditingController(text: widget.paper.title);
  late final TextEditingController sectionCtl =
      TextEditingController(text: widget.paper.pages.first.section);
  late final TextEditingController cwCtl =
      TextEditingController(text: widget.paper.customW.round().toString());
  late final TextEditingController chCtl =
      TextEditingController(text: widget.paper.customH.round().toString());

  NPage get pg => paper.pages[cur];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    gBodyFont = paper.bodyFont;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && !exporting) _save();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _auto?.cancel();
    saveProject(paper);
    tc.dispose();
    titleCtl.dispose();
    sectionCtl.dispose();
    cwCtl.dispose();
    chCtl.dispose();
    super.dispose();
  }

  Future<void> _save({bool msg = false}) async {
    _auto?.cancel();
    await saveProject(paper);
    if (msg && mounted) toast(context, 'اخبار محفوظ ہو گیا');
  }

  void _dirty() {
    _auto?.cancel();
    _auto = Timer(const Duration(seconds: 2), () {
      _save();
    });
  }

  void _mut(VoidCallback f) {
    setState(f);
    _dirty();
  }

  void _refresh() => _mut(() {});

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
                  onTap: () {
                    Navigator.pop(ctx);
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

  Widget _pagePanel() {
    final sk = sizeKeys().contains(paper.sizeKey) ? paper.sizeKey : kSizeBroad;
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
        chipsRow('اخبار کا فونٹ', kFontNames, paper.bodyFont, (i) {
          _mut(() {
            paper.bodyFont = i;
            gBodyFont = i;
          });
        }),
        SwitchListTile(
          dense: true,
          title: const Text('صفحہ نمبر دکھائیں'),
          value: paper.pageNos,
          onChanged: (v) => _mut(() => paper.pageNos = v),
        ),
        const Divider(),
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
        const SizedBox(height: 24),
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
        onDuplicate: _duplicateBlock,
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
    return Scaffold(
      appBar: AppBar(
        title: Text(paper.title, overflow: TextOverflow.ellipsis),
        actions: [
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
                    if (!fitted) {
                      fitted = true;
                      WidgetsBinding.instance
                          .addPostFrameCallback((_) => _fit());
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
