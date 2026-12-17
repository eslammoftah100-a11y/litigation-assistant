import 'package:material_ui/material_ui.dart';

import '../core/arabic.dart';
import '../core/memo_composer.dart';
import '../core/models.dart';
import 'theme.dart';

/// معاينة تقريبية للمذكرة على ورقة بيضاء (الشكل النهائي من القالب في ملف Word).
class MemoPreview extends StatelessWidget {
  const MemoPreview({super.key, required this.c, required this.blocks, required this.letterhead, this.title});
  final String? title;
  final CaseFile c;
  final List<Block> blocks;
  final Letterhead letterhead;

  static const ink = Color(0xFF1B1B1B);
  static const inkSoft = Color(0xFF4A4A4A);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(44, 34, 44, 40),
      decoration: BoxDecoration(
        color: const Color(0xFFFCFBF7),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Lux.goldDeep, width: 1.2),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 26, offset: Offset(0, 12))],
      ),
      child: DefaultTextStyle(
        style: const TextStyle(fontFamily: Lux.heading, color: ink, fontSize: 16, height: 1.9),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final l in [letterhead.org1, letterhead.org2, letterhead.org3, letterhead.org4])
                  Text(l, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, height: 1.5)),
              ]),
            ),
            Container(
              width: 250,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(border: Border.all(color: inkSoft)),
              child: DefaultTextStyle(
                style: const TextStyle(fontFamily: Lux.body, color: ink, fontSize: 11.5, height: 1.6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _kv('اسم الطاعن', c.plaintiff),
                  _kv('رقم الدعوى', '${c.caseNo} لسنة ${c.caseYear} ق'),
                  _kv('المحكمة', c.court),
                  _kv('رقم التسجيل', c.regNo),
                  _kv('سنوات النزاع', c.years),
                ]),
              ),
            ),
          ]),
          const SizedBox(height: 14),
          Center(
            child: Text(title ?? (c.kind == MemoKind.expertReply ? 'مذكرة بالرد على تقرير الخبير المودع في الدعوى' : 'مذكـرة بدفــاع'),
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, decoration: TextDecoration.underline)),
          ),
          if (c.kind == MemoKind.petitionReply) ...[
            Center(child: Text('${letterhead.center} - بصفته مطعون ضده', style: const TextStyle(fontWeight: FontWeight.w700))),
            const Center(child: Text('ضــــد', style: TextStyle(fontSize: 20))),
            Center(child: Text('${c.plaintiff.isEmpty ? '{الطاعن}' : c.plaintiff} - بصفته طاعن في الدعوى عاليه', style: const TextStyle(fontWeight: FontWeight.w700))),
          ],
          const SizedBox(height: 8),
          for (final b in blocks) _block(b),
          const SizedBox(height: 26),
          Row(children: [
            for (final (t, n) in [
              (letterhead.sigTitle1, letterhead.sigName1),
              (letterhead.sigTitle2, letterhead.sigName2),
              (letterhead.sigTitle3, letterhead.sigName3),
            ])
              Expanded(
                child: Column(children: [
                  Text(t, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                  Text('( $n )', style: const TextStyle(fontSize: 14)),
                ]),
              ),
          ]),
        ]),
      ),
    );
  }

  Widget _kv(String k, String v) => Row(children: [
        SizedBox(width: 82, child: Text(k, style: const TextStyle(fontWeight: FontWeight.w700))),
        Expanded(child: Text(v.isEmpty ? '—' : v)),
      ]);

  Widget _block(Block b) {
    if (b is TableBlock) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 30),
        child: Table(
          border: TableBorder.all(color: inkSoft),
          children: [
            TableRow(
                decoration: const BoxDecoration(color: Color(0xFFEDE7D6)),
                children: [for (final h in b.data.headers) _cell(h, bold: true)]),
            for (final r in b.data.rows) TableRow(children: [for (var i = 0; i < b.data.headers.length; i++) _cell(i < r.length ? r[i] : '')]),
          ],
        ),
      );
    }
    final p = b as ParaBlock;
    final spans = [
      for (final s in p.segs)
        TextSpan(
          text: fixTanween(s.text),
          style: s.emphasis ? const TextStyle(fontWeight: FontWeight.w700, decoration: TextDecoration.underline) : null,
        ),
    ];
    TextStyle? st;
    var align = TextAlign.justify;
    var pad = const EdgeInsets.only(bottom: 6);
    switch (p.proto) {
      case 'SECTION' || 'SUBSECTION' || 'REQ_SECTION':
        st = const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, decoration: TextDecoration.underline);
        align = TextAlign.center;
        pad = const EdgeInsets.only(top: 12, bottom: 6);
      case 'INTRO':
        st = const TextStyle(decoration: TextDecoration.underline);
        align = TextAlign.center;
      case 'DEF_HEADING':
        st = const TextStyle(fontWeight: FontWeight.w700, decoration: TextDecoration.underline, fontSize: 17);
        pad = const EdgeInsets.only(top: 10, bottom: 4);
      case 'CLAIM' || 'CONCLUSION' || 'CLOSING' || 'CLOSING2' || 'REQ_GROUP':
        st = const TextStyle(fontWeight: FontWeight.w700);
      case 'REQ_INTRO':
        st = const TextStyle(fontWeight: FontWeight.w700, fontSize: 18, decoration: TextDecoration.underline);
      case 'REQ':
        st = const TextStyle(fontWeight: FontWeight.w700, fontSize: 17);
        return Padding(
          padding: const EdgeInsetsDirectional.only(start: 24, bottom: 4),
          child: Text.rich(TextSpan(children: [const TextSpan(text: '-  '), ...spans]), style: st),
        );
      case 'BLANK':
        return const SizedBox(height: 10);
    }
    return Padding(padding: pad, child: Text.rich(TextSpan(children: spans), style: st, textAlign: align));
  }

  Widget _cell(String t, {bool bold = false}) => Padding(
        padding: const EdgeInsets.all(6),
        child: Text(t, textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, fontWeight: bold ? FontWeight.w700 : FontWeight.w400)),
      );
}
