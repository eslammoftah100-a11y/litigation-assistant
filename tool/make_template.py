#!/usr/bin/env python3
"""يحوّل مذكرة معتمدة (docx) إلى قالب لمساعد الدعاوى.

الاستعمال:
    python3 tool/make_template.py <المذكرة_المصدر.docx> <القالب_الناتج.docx> petition|expert

ما يفعله:
- يُبقي الإطار والشعار والترويسات والتذييلات والأنماط كما هي تماماً.
- يستبدل بيانات صندوق الطاعن العلوي وترويسة التتابع بعلامات ⟦...⟧.
- يحذف متن المذكرة، ويضع مكانه «فقرات نموذجية» تحمل التنسيق فقط
  (فقرة ⟦P:اسم⟧ فيها مقطع عادي ومقطع عريض)، ويستنسخها التطبيق عند البناء.
- لا يحتفظ بأي نص من المذكرة المصدر عدا العبارات الثابتة (الأطراف، العناوين، التوقيع).

لا يدخل في المستودع أي قالب أو مذكرة: يُشغَّل هذا الملف خارجه.
"""
import copy
import re
import sys
import zipfile

from lxml import etree

W_NS = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main'
NS = {'w': W_NS, 'mc': 'http://schemas.openxmlformats.org/markup-compatibility/2006'}
W = '{%s}' % W_NS


def text(el):
    return ''.join(t.text or '' for t in el.iter(W + 't'))


def norm(s):
    s = re.sub('[\u0640\u064B-\u0652]', '', s)  # تطويل وتشكيل
    s = re.sub('[أإآ]', 'ا', s)
    return re.sub(r'\s+', ' ', s).strip()


def find_para(body, start, exclude=()):
    for el in body:
        if etree.QName(el).localname != 'p' or el in exclude:
            continue
        if norm(text(el)).startswith(norm(start)):
            return el
    raise SystemExit('لم أجد فقرة تبدأ بـ: ' + start)


def find_empty(body, after):
    seen = False
    for el in body:
        if el is after:
            seen = True
            continue
        if seen and etree.QName(el).localname == 'p' and not text(el).strip() and el.find('.//w:drawing', NS) is None and el.find('w:pPr/w:numPr', NS) is None:
            return el
    raise SystemExit('لم أجد فقرة فارغة')


def run_styles(p):
    """(تنسيق المتن، تنسيق الإبراز): المتن = التنسيق الغالب بطول النص،
    والإبراز = تنسيق أول مقطع إن اختلف عنه (مثل «وهذا النعي مردود عليه»)، وإلا المتن نفسه عريضاً."""
    weights = {}
    first = None
    for r in p.findall('w:r', NS):
        t = text(r)
        if not t.strip():
            continue
        rp = r.find('w:rPr', NS)
        key = etree.tostring(rp) if rp is not None else b''
        if key not in weights:
            weights[key] = [0, rp]
        weights[key][0] += len(t.strip())
        if first is None:
            first = (key, rp)
    if not weights:
        rp = p.find('w:pPr/w:rPr', NS)
        base = copy.deepcopy(rp) if rp is not None else etree.Element(W + 'rPr')
        base.tag = W + 'rPr'
        return base, _boldened(base)
    dom_key = max(weights, key=lambda k: weights[k][0])
    plain = weights[dom_key][1]
    if plain is None:
        plain = etree.Element(W + 'rPr')
    if first[0] != dom_key and first[1] is not None:
        emph = first[1]
    else:
        emph = _boldened(plain)
    return plain, emph


def _boldened(rp):
    bold = copy.deepcopy(rp)
    if bold.find('w:b', NS) is None:
        bold.insert(_pos_after(bold, ('rStyle', 'rFonts')), etree.Element(W + 'b'))
    if bold.find('w:bCs', NS) is None:
        bold.insert(_pos_after(bold, ('rStyle', 'rFonts', 'b', 'i', 'iCs')), etree.Element(W + 'bCs'))
    return bold


def _pos_after(rp, names):
    pos = 0
    for i, c in enumerate(rp):
        if etree.QName(c).localname in names:
            pos = i + 1
    return pos


def make_run(rpr, t):
    r = etree.Element(W + 'r')
    if rpr is not None:
        r.append(copy.deepcopy(rpr))
    te = etree.SubElement(r, W + 't')
    te.text = t
    te.set('{http://www.w3.org/XML/1998/namespace}space', 'preserve')
    return r


def prototype(p, name):
    """فقرة نموذجية: نفس pPr، ومقطعان (عادي ثم عريض)."""
    plain, bold = run_styles(p)
    out = etree.Element(W + 'p')
    ppr = p.find('w:pPr', NS)
    if ppr is not None:
        out.append(copy.deepcopy(ppr))
    out.append(make_run(plain, '⟦P:%s⟧' % name))
    out.append(make_run(bold, '⟦B⟧'))
    return out


def set_runs_text(p, new_text, keep_tail_from=None):
    """يكتب النص في أول مقطع ويفرغ الباقي (أو يُبقي ما بعد keep_tail_from)."""
    runs = [r for r in p.findall('.//w:r', NS) if r.find('w:t', NS) is not None]
    first = True
    for r in runs:
        for t in r.findall('w:t', NS):
            if first:
                t.text = new_text
                t.set('{http://www.w3.org/XML/1998/namespace}space', 'preserve')
                first = False
            else:
                t.text = ''


def fill_box(box):
    """صندوق الطاعن: يُعرَّف كل حقل بعنوانه، ويُكتب بعده رمز الحقل."""
    labels = [
        ('اسم الطاعن', '⟦PLAINTIFF⟧'),
        ('رقم الدعوى', '⟦CASE_NO⟧ لسنة ⟦CASE_YEAR⟧ ق'),
        ('المحكمة', '⟦COURT⟧'),
        ('رقم التسجيل', '⟦REG_NO⟧'),
        ('سنوات النزاع', '⟦YEARS⟧'),
    ]
    for cell_parent in box.iter(W + 'tc'):
        pass
    # الصندوق جدول داخل txbxContent (في Choice وفي Fallback): كل صف = عنوان | قيمة
    count = 0
    for tbl in box.iter(W + 'tbl'):
        for tr in tbl.findall('w:tr', NS):
            cells = tr.findall('w:tc', NS)
            if len(cells) < 2:
                continue
            label = norm(text(cells[0]))
            if label == norm('اسم الطاعن'):
                lps = cells[0].findall('w:p', NS)
                for i, p in enumerate(lps):
                    set_runs_text(p, '⟦LBL_PARTY⟧' if i == 0 else '')
            for lab, token in labels:
                if norm(lab) == label:
                    for i, p in enumerate(cells[1].findall('w:p', NS)):
                        set_runs_text(p, token if i == 0 else '')
                    count += 1
    if count < 10:  # خمسة حقول × (Choice + Fallback)
        raise SystemExit('حقول الصندوق غير مكتملة: %d' % count)


def title_box(box, kind):
    """عنوان المذكرة داخل الصندوق نفسه (في نموذج تقرير الخبير يأتي في فقرة بعد الجدول)."""
    return


def build(src, dst, kind):
    zin = zipfile.ZipFile(src)
    files = {n: zin.read(n) for n in zin.namelist()}
    doc = etree.fromstring(files['word/document.xml'])
    body = doc.find('w:body', NS)
    elements = list(body)
    box = elements[0]
    sect = elements[-1]
    fill_box(box)

    protos = []
    fixed = []
    if kind == 'petition':
        party1 = find_para(body, 'مركز كبار ومتوسطي الممولين')
        _replace_in_runs(party1, 'مركز كبار ومتوسطي الممولين وجه بحري', '⟦CENTER⟧')
        vs = find_para(body, 'ضد')
        party2 = vs.getnext()
        set_runs_text(party2, '⟦PLAINTIFF⟧  - بصفته طاعن في الدعوى عاليه')
        fixed = [party1, vs, party2]
        spec = [
            ('SECTION', 'الوقائع'),
            ('BODY', 'بجلسة'),
            ('INTRO', 'تمثلت أوجه'),
            ('DEF_HEADING', 'اولاً : بشأن'),
            ('CLAIM', 'يطلب الطاعن'),
            ('RESPONSE', 'وهذا النعي مردود عليه ، ذلك أن الثابت بتقرير الفحص'),
            ('CONCLUSION', 'وهدياً بما تقدم، يكون نعي'),
            ('BULLET', 'الاستناد إلى بيانات الجمارك'),
            ('CLOSING', 'ومن جماع ما تقدم'),
            ('CLOSING2', 'الأمر الذي يضحى معه'),
            ('REQ_INTRO', 'وبناءً عليه'),
            ('REQ', 'رفــــض الدعــــــوى'),
        ]
    else:  # expert
        spec = [
            ('SECTION', 'الوقائع'),
            ('BODY', 'وعلى أثر ذلك تم إخطار'),
            ('SUBSECTION', 'النتيجة النهائية لتقرير الخبير'),
            ('QUOTE', '" أن النزاع'),
            ('DEF_HEADING', 'أولاً : ندفع'),
            ('RESPONSE', 'لما كان تقرير الخبير'),
            ('BULLET', 'تم إخطار الشركة بمطالبة'),
            ('CLOSING', 'ومن جماع ما تقدم'),
            ('CLOSING2', 'وبذلك يضحى'),
            ('REQ_SECTION', 'الطلبات الختامية'),
            ('REQ_INTRO', 'بناءً عليه نلتمس'),
            ('REQ_GROUP', 'أولاً – بصفة أصلية'),
            ('REQ', 'عدم قبول الدعوى'),
        ]
    for name, start in spec:
        protos.append(prototype(find_para(body, start), name))

    sig_titles = find_para(body, 'باحث قانوني')
    sig_names = sig_titles.getnext()
    width = text_width(doc)
    sig_tbl = _sig_table(sig_titles, sig_names, width)

    # الجدول النموذجي: أول جدول في المتن بعد الصندوق
    table = next(el for el in elements[1:-1] if etree.QName(el).localname == 'tbl')
    tproto = copy.deepcopy(table)
    rows = tproto.findall('w:tr', NS)
    for tr in rows[2:]:
        tproto.remove(tr)
    for tr in rows[:2]:
        for tc in tr.findall('w:tc', NS):
            for i, p in enumerate(tc.findall('w:p', NS)):
                set_runs_text(p, '⟦CELL⟧' if i == 0 else '')
    blank = prototype(find_empty(body, box), 'BLANK')

    # المتن الجديد: الصندوق، الأطراف الثابتة، علامة بداية المحتوى، النماذج، التوقيع، sectPr
    for el in elements[1:-1]:
        body.remove(el)
    pos = 1
    for el in fixed:
        body.insert(pos, el)
        pos += 1
    marker = prototype(find_para_from(protos, 'BODY'), 'CONTENT')
    body.insert(pos, marker)
    pos += 1
    for el in protos + [blank]:
        body.insert(pos, el)
        pos += 1
    tproto_wrap = tproto
    tproto_wrap.insert(0, etree.Comment('⟦T:TABLE⟧'))
    body.insert(pos, tproto_wrap)
    pos += 1
    body.insert(pos, sig_tbl)

    # عنوان المذكرة رمزٌ يملؤه التطبيق حسب المرحلة (بنفس تنسيق العنوان الأصلي)
    # قد يقع العنوان في نفس فقرة مرساة الصندوق، فيُعالج على مستوى المقاطع (runs)
    found = False
    for t in list(doc.iter(W + 't')):
        if not found and t.text and (norm(t.text) == 'مذكرة' or norm(t.text).startswith('مذكرة ب')):
            t.text = '⟦MEMO_TITLE⟧'
            run = t.getparent()
            for sib in run.itersiblings():
                if sib.tag == W + 'r' and sib.find('.//w:drawing', NS) is None and sib.find('.//mc:AlternateContent', NS) is None:
                    for x in sib.iter(W + 't'):
                        x.text = ''
            found = True
    if not found:
        raise SystemExit('لم أجد عنوان المذكرة')

    files['word/document.xml'] = etree.tostring(doc, xml_declaration=True, encoding='UTF-8', standalone=True)

    # ترويسة التتابع: رقم الدعوى والسنة
    for name in list(files):
        if re.match(r'word/header\d+\.xml', name):
            h = etree.fromstring(files[name])
            if 'في الدعوى رقم' in text(h) or 'تابع' in text(h):
                ts = list(h.iter(W + 't'))
                for k, t in enumerate(ts):
                    if t.text and 'مذكرة' in t.text:
                        if 'في الدعوى رقم' in t.text:
                            t.text = re.sub(r'مذكرة.*?(?=\s*في الدعوى رقم)', '⟦MEMO_TITLE_PLAIN⟧', t.text, count=1)
                        else:
                            t.text = t.text[:t.text.index('مذكرة')] + '⟦MEMO_TITLE_PLAIN⟧ '
                            para = next(a for a in t.iterancestors() if a.tag == W + 'p')
                            same = list(para.iter(W + 't'))
                            for x in same[same.index(t) + 1:]:
                                if x.text and 'في الدعوى رقم' in x.text:
                                    x.text = x.text[x.text.index('في الدعوى رقم'):]
                                    break
                                x.text = ''
                        break
                for i, t in enumerate(ts):
                    if t.text and 'في الدعوى رقم' in t.text:
                        nums = [x for x in ts[i + 1:] if x.text and x.text.strip()]
                        if len(nums) >= 3:
                            nums[0].text = '⟦CASE_NO⟧'
                            nums[2].text = '⟦CASE_YEAR⟧'
                    if t.text and 'المرفوعة من' in t.text:
                        head = t.text[:t.text.index('المرفوعة من')]
                        t.text = head + 'المرفوعة من / ⟦PLAINTIFF⟧'
                        for x in ts[i + 1:]:
                            if x.text and x.text.strip():
                                x.text = ''
                files[name] = etree.tostring(h, xml_declaration=True, encoding='UTF-8', standalone=True)

    # الترويسة الأولى والتذييلات: رموز قابلة للتعديل من الإعدادات
    org_map = [('وزارة المالية', '⟦ORG1⟧'), ('مصلحة الضرائب المصرية', '⟦ORG2⟧'),
               ('مركز كبار ومتوسطي الممولين وجه بحري', '⟦ORG3⟧'), ('الإدارة العامة للقضايا', '⟦ORG4⟧')]
    for name in list(files):
        if not re.match(r'word/(header|footer)\d+\.xml', name):
            continue
        h = etree.fromstring(files[name])
        full = text(h)
        if 'وزارة المالية' in full:
            for t in h.iter(W + 't'):
                for old, tok in org_map:
                    if t.text and t.text.strip() == old:
                        t.text = t.text.replace(old, tok)
        elif 'تابع' in full:
            for t in h.iter(W + 't'):
                if t.text and 'مركز كبار ومتوسطي الممولين وجه بحري' in t.text:
                    t.text = t.text.replace('مركز كبار ومتوسطي الممولين وجه بحري', '⟦CENTER⟧')
        for t in h.iter(W + 't'):
            if t.text and 'باحث قانوني' in t.text:
                t.text = t.text.replace('باحث قانوني', '⟦FOOT_TITLE⟧')
            if t.text and 'أ/ إسلام مفتاح' in t.text:
                t.text = re.sub(r'أ/ إسلام مفتاح', '⟦FOOT_NAME⟧', t.text)
        files[name] = etree.tostring(h, xml_declaration=True, encoding='UTF-8', standalone=True)

    # خصائص الملف: بلا اسم كاتب أو عنوان سابق
    if 'docProps/core.xml' in files:
        core = etree.fromstring(files['docProps/core.xml'])
        for el in core:
            if etree.QName(el).localname in ('title', 'subject', 'creator', 'lastModifiedBy', 'description', 'keywords'):
                el.text = ''
        files['docProps/core.xml'] = etree.tostring(core, xml_declaration=True, encoding='UTF-8', standalone=True)

    with zipfile.ZipFile(dst, 'w', zipfile.ZIP_DEFLATED) as zout:
        for n in zin.namelist():
            zout.writestr(n, files[n])


def _replace_in_runs(p, old, new):
    for t in p.iter(W + 't'):
        if t.text and old in t.text:
            t.text = t.text.replace(old, new)
            return
    raise SystemExit('لم أجد: ' + old)


def text_width(doc):
    sect = doc.find('w:body/w:sectPr', NS)
    w = int(sect.find('w:pgSz', NS).get(W + 'w'))
    mar = sect.find('w:pgMar', NS)
    return w - int(mar.get(W + 'left')) - int(mar.get(W + 'right'))


def _cell_para(src, txt):
    """فقرة خلية بنفس خصائص فقرة الأصل وخط أول نص فيها، متمركزة."""
    runs = [r for r in src.findall('w:r', NS) if text(r).strip()]
    rpr = runs[0].find('w:rPr', NS) if runs else None
    p = etree.Element(W + 'p')
    ppr = copy.deepcopy(src.find('w:pPr', NS)) if src.find('w:pPr', NS) is not None else etree.Element(W + 'pPr')
    for tag in ('pStyle', 'tabs', 'jc', 'ind', 'numPr'):
        for x in ppr.findall('w:' + tag, NS):
            ppr.remove(x)
    if ppr.find('w:bidi', NS) is None:
        ppr.insert(0, etree.Element(W + 'bidi'))
    sp = ppr.find('w:spacing', NS)
    if sp is not None:
        sp.set(W + 'after', '0')
    jc = etree.Element(W + 'jc', {W + 'val': 'center'})
    rp = ppr.find('w:rPr', NS)
    if rp is not None:
        rp.addprevious(jc)
    else:
        ppr.append(jc)
    p.append(ppr)
    r = etree.SubElement(p, W + 'r')
    if rpr is not None:
        r.append(copy.deepcopy(rpr))
    t = etree.SubElement(r, W + 't')
    t.text = txt
    t.set('{http://www.w3.org/XML/1998/namespace}space', 'preserve')
    return p


def _sig_table(titles, names, width):
    """التوقيعات في جدول بلا حدود من ثلاثة أعمدة: يثبت الشكل في Word وغيره مهما طالت الأسماء."""
    ext = 400
    total = width + 2 * ext
    col = total // 3
    tbl = etree.Element(W + 'tbl')
    pr = etree.SubElement(tbl, W + 'tblPr')
    etree.SubElement(pr, W + 'bidiVisual')
    etree.SubElement(pr, W + 'tblW', {W + 'w': str(col * 3), W + 'type': 'dxa'})
    etree.SubElement(pr, W + 'jc', {W + 'val': 'center'})
    b = etree.SubElement(pr, W + 'tblBorders')
    for side in ('top', 'left', 'bottom', 'right', 'insideH', 'insideV'):
        etree.SubElement(b, W + side, {W + 'val': 'nil'})
    etree.SubElement(pr, W + 'tblLayout', {W + 'type': 'fixed'})
    m = etree.SubElement(pr, W + 'tblCellMar')
    for side in ('left', 'right'):
        etree.SubElement(m, W + side, {W + 'w': '40', W + 'type': 'dxa'})
    etree.SubElement(pr, W + 'tblLook', {W + 'val': '0000', W + 'firstRow': '0', W + 'lastRow': '0',
                                         W + 'firstColumn': '0', W + 'lastColumn': '0', W + 'noHBand': '1', W + 'noVBand': '1'})
    grid = etree.SubElement(tbl, W + 'tblGrid')
    for _ in range(3):
        etree.SubElement(grid, W + 'gridCol', {W + 'w': str(col)})
    for src, cells in ((titles, ['⟦SIG_T1⟧', '⟦SIG_T2⟧', '⟦SIG_T3⟧']),
                       (names, ['( ⟦SIG_N1⟧ )', '( ⟦SIG_N2⟧ )', '( ⟦SIG_N3⟧ )'])):
        tr = etree.SubElement(tbl, W + 'tr')
        trpr = etree.SubElement(tr, W + 'trPr')
        etree.SubElement(trpr, W + 'cantSplit')
        for c in cells:
            tc = etree.SubElement(tr, W + 'tc')
            tcpr = etree.SubElement(tc, W + 'tcPr')
            etree.SubElement(tcpr, W + 'tcW', {W + 'w': str(col), W + 'type': 'dxa'})
            tc.append(_cell_para(src, c))
    return tbl


def _tabbed(p, cells, width):
    """سطر توقيع: ثلاثة أعمدة بعلامات جدولة متمركزة، بنفس الخط والحجم."""
    runs = [r for r in p.findall('w:r', NS) if text(r).strip()]
    rpr = runs[0].find('w:rPr', NS) if runs else None
    for r in p.findall('w:r', NS):
        p.remove(r)
    ppr = p.find('w:pPr', NS)
    if ppr is None:
        ppr = etree.SubElement(p, W + 'pPr')
        p.insert(0, ppr)
    for tag in ('tabs', 'jc', 'ind'):
        for x in ppr.findall('w:' + tag, NS):
            ppr.remove(x)
    tabs = etree.Element(W + 'tabs')
    for frac in (0.2, 0.5, 0.8):
        etree.SubElement(tabs, W + 'tab', {W + 'val': 'center', W + 'pos': str(int(width * frac))})
    # موضع tabs في pPr: بعد pStyle/keepNext/... وقبل spacing
    pos = 0
    for i, c in enumerate(ppr):
        if etree.QName(c).localname in ('pStyle', 'keepNext', 'keepLines', 'pageBreakBefore', 'framePr',
                                       'widowControl', 'numPr', 'suppressLineNumbers', 'pBdr', 'shd'):
            pos = i + 1
    ppr.insert(pos, tabs)
    # مسافة بادئة صريحة (النمط قد يفرض إزاحة معلّقة) مع امتداد خفيف خارج الهامش كالأصل
    ind = etree.Element(W + 'ind', {W + 'left': '-400', W + 'right': '-400', W + 'firstLine': '0'})
    after = ppr.find('w:spacing', NS)
    if after is not None:
        after.addnext(ind)
    else:
        ppr.insert(pos + 1, ind)
    if ppr.find('w:bidi', NS) is None:
        ppr.insert(pos, etree.Element(W + 'bidi'))
    for cell in cells:
        r = etree.SubElement(p, W + 'r')
        if rpr is not None:
            r.append(copy.deepcopy(rpr))
        etree.SubElement(r, W + 'tab')
        t = etree.SubElement(r, W + 't')
        t.text = cell
        t.set('{http://www.w3.org/XML/1998/namespace}space', 'preserve')


def find_para_from(protos, name):
    for p in protos:
        if '⟦P:%s⟧' % name in text(p):
            return p
    raise SystemExit(name)


if __name__ == '__main__':
    if len(sys.argv) != 4 or sys.argv[3] not in ('petition', 'expert'):
        raise SystemExit(__doc__)
    build(sys.argv[1], sys.argv[2], sys.argv[3])
    print('تم:', sys.argv[2])
