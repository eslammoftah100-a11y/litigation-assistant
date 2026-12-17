/// المواعيد القريبة: الجلسات القادمة وآخر موعد تقديري للطعن.
library;

import 'models.dart';

enum AgendaKind { session, appealDeadline }

class AgendaItem {
  AgendaItem(this.lawsuit, this.kind, this.date);
  final Lawsuit lawsuit;
  final AgendaKind kind;
  final DateTime date;

  int daysLeft(DateTime today) =>
      DateTime(date.year, date.month, date.day).difference(DateTime(today.year, today.month, today.day)).inDays;

  String get label => kind == AgendaKind.session ? 'جلسة' : 'آخر موعد تقديري للطعن';
}

/// ميعاد الطعن التقديري: ستون يوماً من تاريخ الحكم.
DateTime? appealDeadline(Lawsuit l) {
  final d = parseDmy(l.judgmentSession);
  return d?.add(const Duration(days: 60));
}

/// المواعيد خلال [days] يوماً، مع ما فات موعده ولم يُحدَّث.
List<AgendaItem> agenda(List<Lawsuit> all, {int days = 30, DateTime? now}) {
  final today = now ?? DateTime.now();
  final out = <AgendaItem>[];
  for (final l in all) {
    if (l.status == LawsuitStatus.closed || l.status == LawsuitStatus.supremeJudged) continue;
    final s = parseDmy(l.nextSession);
    if (s != null) {
      final it = AgendaItem(l, AgendaKind.session, s);
      final left = it.daysLeft(today);
      if (left >= -7 && left <= days) out.add(it);
    }
    final pendingAppeal = l.status == LawsuitStatus.judged ||
        l.status == LawsuitStatus.opinionPrepared ||
        l.status == LawsuitStatus.appealRequested;
    final d = appealDeadline(l);
    if (pendingAppeal && d != null) {
      final it = AgendaItem(l, AgendaKind.appealDeadline, d);
      final left = it.daysLeft(today);
      if (left >= -3 && left <= 60) out.add(it);
    }
  }
  out.sort((a, b) => a.date.compareTo(b.date));
  return out;
}
