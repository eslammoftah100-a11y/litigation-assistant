/// نماذج البيانات: الدعوى، نقطة النزاع، الدفع في المكتبة.
library;

import 'dart:convert';

/// نوع المذكرة (مراحل الدعوى).
enum MemoKind {
  petitionReply('الرد على عريضة الدعوى', 'قالب_الرد_على_العريضة.docx', 'عريضة الدعوى'),
  expertReply('الرد على تقرير الخبير', 'قالب_الرد_على_تقرير_الخبير.docx', 'تقرير الخبير'),
  judgmentOpinion('الرأي في الحكم', 'قالب_الرأي_في_الحكم.docx', 'الحكم'),
  appeal('الطعن على الحكم', 'قالب_الطعن_على_الحكم.docx', 'الحكم المطعون فيه');

  const MemoKind(this.label, this.templateFile, this.documentName);
  final String label;
  final String templateFile;

  /// اسم المستند الذي تبدأ منه المرحلة.
  final String documentName;

  /// مراحل تقوم على حكم صادر (لها بيانات الحكم).
  bool get isJudgment => this == judgmentOpinion || this == appeal;

  /// المراحل التي هيكلها كهيكل الرد على تقرير الخبير (بلا ناحية شكلية ولا نعي).
  bool get expertLike => this != petitionReply;

  /// القالب البديل إن لم يُستورد قالب خاص بالمرحلة.
  MemoKind? get fallback => isJudgment ? expertReply : null;

  static MemoKind parse(String? s) =>
      MemoKind.values.firstWhere((k) => k.name == s, orElse: () => MemoKind.petitionReply);
}

/// صف في جدول (مثل جدول قرار اللجنة: السنة | صافي الربح | بالحروف).
class TableData {
  TableData({required this.headers, required this.rows});
  List<String> headers;
  List<List<String>> rows;

  Map<String, dynamic> toJson() => {'headers': headers, 'rows': rows};
  factory TableData.fromJson(Map<String, dynamic> j) => TableData(
        headers: List<String>.from(j['headers'] ?? const []),
        rows: [for (final r in (j['rows'] ?? const [])) List<String>.from(r)],
      );
}

class DisputePoint {
  DisputePoint({
    required this.title,
    this.claim = '',
    this.amount = '',
    this.years = '',
    List<String>? response,
    this.conclusion = '',
    List<String>? defenseIds,
    this.source = '',
  })  : response = response ?? [],
        defenseIds = defenseIds ?? [];

  /// عنوان الوجه: «بشأن ...»
  String title;

  /// نص نعي الطاعن كما يُكتب في المذكرة («ينعى الطاعن على ...»).
  String claim;

  /// المبلغ المتنازع عليه (نص حر، مثل 500000 جنيه).
  String amount;
  String years;

  /// فقرات الرد («وهذا النعي مردود عليه ...»).
  List<String> response;

  /// فقرة الخلاصة («وهدياً بما تقدم ...»).
  String conclusion;

  /// الدفوع المستخدمة من المكتبة.
  List<String> defenseIds;

  /// المقتطف الذي استُخرج منه الوجه من العريضة.
  String source;

  Map<String, dynamic> toJson() => {
        'title': title,
        'claim': claim,
        'amount': amount,
        'years': years,
        'response': response,
        'conclusion': conclusion,
        'defenseIds': defenseIds,
        'source': source,
      };

  factory DisputePoint.fromJson(Map<String, dynamic> j) => DisputePoint(
        title: j['title'] ?? '',
        claim: j['claim'] ?? '',
        amount: j['amount'] ?? '',
        years: j['years'] ?? '',
        response: List<String>.from(j['response'] ?? const []),
        conclusion: j['conclusion'] ?? '',
        defenseIds: List<String>.from(j['defenseIds'] ?? const []),
        source: j['source'] ?? '',
      );
}

class CaseFile {
  CaseFile({
    required this.id,
    this.kind = MemoKind.petitionReply,
    this.caseNo = '',
    this.caseYear = '',
    this.court = 'القضاء الإداري بالبحيرة',
    this.plaintiff = '',
    this.regNo = '',
    this.years = '',
    this.taxType = '',
    this.committeeName = '',
    this.appealNo = '',
    this.appealYear = '',
    this.sessionDate = '',
    List<String>? facts,
    this.decisionTable,
    List<String>? decisionAfterTable,
    this.formalSection = '',
    this.expertResult = '',
    this.judgmentCourt = '',
    this.judgmentCircuit = '',
    this.judgmentSession = '',
    this.judgmentOperative = '',
    List<String>? judgmentReasons,
    this.judgmentNotifiedOn = '',
    this.linkedCaseId = '',
    List<ChatMsg>? chat,
    List<String>? closing,
    List<String>? requests,
    List<DisputePoint>? points,
    List<String>? documents,
    this.sourceText = '',
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : facts = facts ?? [],
        decisionAfterTable = decisionAfterTable ?? [],
        judgmentReasons = judgmentReasons ?? [],
        chat = chat ?? [],
        closing = closing ?? [],
        requests = requests ?? [],
        points = points ?? [],
        documents = documents ?? [],
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  String id;
  MemoKind kind;
  String caseNo;
  String caseYear;
  String court;
  String plaintiff;
  String regNo;
  String years;
  String taxType;
  String committeeName;
  String appealNo;
  String appealYear;
  String sessionDate;

  /// فقرات الوقائع (قبل الجدول).
  List<String> facts;
  TableData? decisionTable;

  /// فقرات الوقائع بعد الجدول.
  List<String> decisionAfterTable;

  /// نص الناحية الشكلية.
  String formalSection;

  /// للرد على تقرير الخبير: النتيجة النهائية للتقرير.
  String expertResult;

  // بيانات الحكم (الرأي في الحكم والطعن)
  String judgmentCourt;
  String judgmentCircuit;
  String judgmentSession;

  /// منطوق الحكم بنصه.
  String judgmentOperative;

  /// أسباب الحكم (ملخصة أو بنصها).
  List<String> judgmentReasons;

  /// تاريخ إعلان الحكم أو العلم به (لحساب ميعاد الطعن).
  String judgmentNotifiedOn;

  /// الدعوى الأصلية التي أُنشئ منها هذا الملف (مثل الطعن من الرأي في الحكم).
  String linkedCaseId;

  /// محادثة المساعد الذكي حول هذه الدعوى.
  List<ChatMsg> chat;
  List<String> closing;
  List<String> requests;
  List<DisputePoint> points;

  /// أسماء ملفات المستندات المحفوظة في مجلد الدعوى.
  List<String> documents;

  /// نص العريضة أو التقرير المقروء (للتحليل).
  String sourceText;
  DateTime createdAt;
  DateTime updatedAt;

  String get displayName {
    final no = caseNo.isEmpty ? '—' : caseNo;
    final yr = caseYear.isEmpty ? '' : ' لسنة $caseYear ق';
    return 'الدعوى $no$yr';
  }

  /// اسم مجلد الدعوى على القرص.
  String get folderName {
    final safe = '${caseNo.isEmpty ? 'بلا_رقم' : caseNo}_${caseYear.isEmpty ? '0' : caseYear}';
    return '${safe}_$id'.replaceAll(RegExp(r'[\\/:*?"<>|\s]'), '_');
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'caseNo': caseNo,
        'caseYear': caseYear,
        'court': court,
        'plaintiff': plaintiff,
        'regNo': regNo,
        'years': years,
        'taxType': taxType,
        'committeeName': committeeName,
        'appealNo': appealNo,
        'appealYear': appealYear,
        'sessionDate': sessionDate,
        'facts': facts,
        'decisionTable': decisionTable?.toJson(),
        'decisionAfterTable': decisionAfterTable,
        'formalSection': formalSection,
        'expertResult': expertResult,
        'judgmentCourt': judgmentCourt,
        'judgmentCircuit': judgmentCircuit,
        'judgmentSession': judgmentSession,
        'judgmentOperative': judgmentOperative,
        'judgmentReasons': judgmentReasons,
        'judgmentNotifiedOn': judgmentNotifiedOn,
        'linkedCaseId': linkedCaseId,
        'chat': [for (final m in chat) m.toJson()],
        'closing': closing,
        'requests': requests,
        'points': [for (final p in points) p.toJson()],
        'documents': documents,
        'sourceText': sourceText,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory CaseFile.fromJson(Map<String, dynamic> j) => CaseFile(
        id: j['id'] ?? DateTime.now().millisecondsSinceEpoch.toString(),
        kind: MemoKind.parse(j['kind']),
        caseNo: j['caseNo'] ?? '',
        caseYear: j['caseYear'] ?? '',
        court: j['court'] ?? '',
        plaintiff: j['plaintiff'] ?? '',
        regNo: j['regNo'] ?? '',
        years: j['years'] ?? '',
        taxType: j['taxType'] ?? '',
        committeeName: j['committeeName'] ?? '',
        appealNo: j['appealNo'] ?? '',
        appealYear: j['appealYear'] ?? '',
        sessionDate: j['sessionDate'] ?? '',
        facts: List<String>.from(j['facts'] ?? const []),
        decisionTable: j['decisionTable'] == null ? null : TableData.fromJson(j['decisionTable']),
        decisionAfterTable: List<String>.from(j['decisionAfterTable'] ?? const []),
        formalSection: j['formalSection'] ?? '',
        expertResult: j['expertResult'] ?? '',
        judgmentCourt: j['judgmentCourt'] ?? '',
        judgmentCircuit: j['judgmentCircuit'] ?? '',
        judgmentSession: j['judgmentSession'] ?? '',
        judgmentOperative: j['judgmentOperative'] ?? '',
        judgmentReasons: List<String>.from(j['judgmentReasons'] ?? const []),
        judgmentNotifiedOn: j['judgmentNotifiedOn'] ?? '',
        linkedCaseId: j['linkedCaseId'] ?? '',
        chat: [for (final m in (j['chat'] ?? const [])) ChatMsg.fromJson(m)],
        closing: List<String>.from(j['closing'] ?? const []),
        requests: List<String>.from(j['requests'] ?? const []),
        points: [for (final p in (j['points'] ?? const [])) DisputePoint.fromJson(p)],
        documents: List<String>.from(j['documents'] ?? const []),
        sourceText: j['sourceText'] ?? '',
        createdAt: DateTime.tryParse(j['createdAt'] ?? ''),
        updatedAt: DateTime.tryParse(j['updatedAt'] ?? ''),
      );

  String encode() => const JsonEncoder.withIndent('  ').convert(toJson());
}

/// رسالة في محادثة المساعد الذكي.
class ChatMsg {
  ChatMsg({required this.fromUser, required this.text, DateTime? at}) : at = at ?? DateTime.now();
  final bool fromUser;
  final String text;
  final DateTime at;

  Map<String, dynamic> toJson() => {'u': fromUser, 't': text, 'at': at.toIso8601String()};
  factory ChatMsg.fromJson(Map<String, dynamic> j) =>
      ChatMsg(fromUser: j['u'] == true, text: j['t'] ?? '', at: DateTime.tryParse(j['at'] ?? ''));
}

/// دفع في مكتبة الدفوع.
class Defense {
  Defense({
    required this.id,
    required this.title,
    this.kind = 'موضوعي',
    List<String>? stages,
    List<String>? keywords,
    this.claimTemplate = '',
    List<String>? response,
    this.conclusion = '',
    this.source = '',
    this.note = '',
  })  : stages = stages ?? ['petitionReply'],
        keywords = keywords ?? [],
        response = response ?? [];

  String id;
  String title;

  /// شكلي | موضوعي
  String kind;

  /// المراحل التي يصلح لها (أسماء MemoKind).
  List<String> stages;

  /// كلمات يُتعرف بها على الوجه في العريضة.
  List<String> keywords;

  /// صياغة نعي الطاعن، يمكن أن تحوي {المبلغ} و{السنوات}.
  String claimTemplate;

  /// فقرات الرد.
  List<String> response;
  String conclusion;

  /// مصدر الصياغة (مثل: مذكرة سابقة).
  String source;

  /// تنبيه للمستخدم عند الاستعمال (ما يجب مطابقته بالمستندات).
  String note;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'kind': kind,
        'stages': stages,
        'keywords': keywords,
        'claimTemplate': claimTemplate,
        'response': response,
        'conclusion': conclusion,
        'source': source,
        'note': note,
      };

  factory Defense.fromJson(Map<String, dynamic> j) => Defense(
        id: j['id'] ?? '',
        title: j['title'] ?? '',
        kind: j['kind'] ?? 'موضوعي',
        stages: List<String>.from(j['stages'] ?? const ['petitionReply']),
        keywords: List<String>.from(j['keywords'] ?? const []),
        claimTemplate: j['claimTemplate'] ?? '',
        response: List<String>.from(j['response'] ?? const []),
        conclusion: j['conclusion'] ?? '',
        source: j['source'] ?? '',
        note: j['note'] ?? '',
      );
}

/// بيانات الترويسة والتوقيعات: قابلة للتعديل ليستعمل التطبيقَ زميلٌ في جهة أخرى.
class Letterhead {
  Letterhead({
    this.org1 = 'وزارة المالية',
    this.org2 = 'مصلحة الضرائب المصرية',
    this.org3 = 'مركز كبار ومتوسطي الممولين وجه بحري',
    this.org4 = 'الإدارة العامة للقضايا',
    this.center = 'مركز كبار ومتوسطي الممولين وجه بحري',
    this.sigTitle1 = 'مأمور القضايا',
    this.sigName1 = 'أ/ إسلام مفتاح',
    this.sigTitle2 = 'مدير الإدارة',
    this.sigName2 = 'أ/ عصام غيث',
    this.sigTitle3 = 'المدير العام',
    this.sigName3 = 'د/ الشيماء مصطفى البيه',
    this.footTitle = 'باحث قانوني',
    this.footName = 'أ/ إسلام مفتاح',
    this.defaultCourt = 'القضاء الإداري بالبحيرة',
    this.logoPath = '',
  });

  String org1, org2, org3, org4, center;
  String sigTitle1, sigName1, sigTitle2, sigName2, sigTitle3, sigName3;
  String footTitle, footName, defaultCourt;

  /// صورة شعار بديلة على الجهاز (فارغ = شعار القالب).
  String logoPath;

  Map<String, String> tokens() => {
        '⟦ORG1⟧': org1,
        '⟦ORG2⟧': org2,
        '⟦ORG3⟧': org3,
        '⟦ORG4⟧': org4,
        '⟦CENTER⟧': center,
        '⟦SIG_T1⟧': sigTitle1,
        '⟦SIG_N1⟧': sigName1,
        '⟦SIG_T2⟧': sigTitle2,
        '⟦SIG_N2⟧': sigName2,
        '⟦SIG_T3⟧': sigTitle3,
        '⟦SIG_N3⟧': sigName3,
        '⟦FOOT_TITLE⟧': footTitle,
        '⟦FOOT_NAME⟧': footName,
      };

  Map<String, dynamic> toJson() => {
        'org1': org1, 'org2': org2, 'org3': org3, 'org4': org4, 'center': center,
        'sigTitle1': sigTitle1, 'sigName1': sigName1, 'sigTitle2': sigTitle2, 'sigName2': sigName2,
        'sigTitle3': sigTitle3, 'sigName3': sigName3, 'footTitle': footTitle, 'footName': footName,
        'defaultCourt': defaultCourt, 'logoPath': logoPath,
      };

  factory Letterhead.fromJson(Map<String, dynamic>? j) {
    final d = Letterhead();
    if (j == null) return d;
    String g(String k, String def) => (j[k] is String) ? j[k] as String : def;
    return Letterhead(
      org1: g('org1', d.org1), org2: g('org2', d.org2), org3: g('org3', d.org3), org4: g('org4', d.org4),
      center: g('center', d.center),
      sigTitle1: g('sigTitle1', d.sigTitle1), sigName1: g('sigName1', d.sigName1),
      sigTitle2: g('sigTitle2', d.sigTitle2), sigName2: g('sigName2', d.sigName2),
      sigTitle3: g('sigTitle3', d.sigTitle3), sigName3: g('sigName3', d.sigName3),
      footTitle: g('footTitle', d.footTitle), footName: g('footName', d.footName),
      defaultCourt: g('defaultCourt', d.defaultCourt), logoPath: g('logoPath', ''),
    );
  }
}

/// إعدادات التطبيق (ملف على الجهاز، بلا مفتاح الذكاء الاصطناعي الذي يُحفظ في خزنة ويندوز).
class AppSettings {
  AppSettings({
    this.aiEnabled = false,
    this.aiModel = 'claude-opus-5-5',
    this.anonymize = true,
    this.allowRawFiles = false,
    Letterhead? letterhead,
  }) : letterhead = letterhead ?? Letterhead();

  bool aiEnabled;
  String aiModel;
  bool anonymize;

  /// السماح بإرسال الملفات الممسوحة ضوئياً كما هي (لا يمكن إخفاء بياناتها قبل الإرسال).
  bool allowRawFiles;
  Letterhead letterhead;

  Map<String, dynamic> toJson() => {
        'aiEnabled': aiEnabled,
        'aiModel': aiModel,
        'anonymize': anonymize,
        'allowRawFiles': allowRawFiles,
        'letterhead': letterhead.toJson(),
      };

  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
        aiEnabled: j['aiEnabled'] ?? false,
        aiModel: j['aiModel'] ?? 'claude-opus-5-5',
        anonymize: j['anonymize'] ?? true,
        allowRawFiles: j['allowRawFiles'] ?? false,
        letterhead: Letterhead.fromJson(j['letterhead']),
      );
}
