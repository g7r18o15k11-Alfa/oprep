import '../content/models.dart';
import '../core/storage.dart';

/// साप्ताहिक चक्र (निदेशक): रविवार — लिखित मॉक (रात 11 बजे तक) + फ़िज़िकल आराम;
/// सोमवार — फ़िज़िकल (PET) टेस्ट-दिवस; सोमवार शाम 6 बजे लीडरबोर्ड अपडेट (Firebase के बाद)।
class Schedule {
  static const mockCloseHour = 23;
  static const leaderboardHour = 18;

  /// मॉक-सूची का आरंभ-रविवार (पहला v0.2 रविवार)
  static final epochSunday = DateTime(2026, 11, 29);

  static bool isPetDay(DateTime now) => now.weekday == DateTime.monday;
  static bool isRestDay(DateTime now) => now.weekday == DateTime.sunday;

  /// इस सप्ताह (सोम–रवि) का रविवार
  static DateTime weekSunday(DateTime now) {
    final d = dateOnly(now);
    return d.add(Duration(days: DateTime.sunday - d.weekday));
  }

  static String weekKey(DateTime now) => dayKey(weekSunday(now));

  /// "इस हफ़्ते के काम" और साप्ताहिक टेस्ट: हफ़्ता सोमवार से रविवार; पहचान = सोमवार का दिन
  static String weekStart(DateTime now) {
    final d = dateOnly(now);
    return dayKey(DateTime(d.year, d.month, d.day - (d.weekday - 1)));
  }

  /// साप्ताहिक टेस्ट शनिवार और रविवार को खुलता है
  static bool weekTestOpen(DateTime now) => now.weekday >= DateTime.saturday;

  /// इस हफ़्ते के बचे दिन (आज समेत नहीं): रविवार = 0
  static int weekDaysLeft(DateTime now) => DateTime.sunday - now.weekday;

  /// आज रविवार है और 23:00 से पहले?
  static bool mockWindowOpen(DateTime now) => now.weekday == DateTime.sunday && now.hour < mockCloseHour;

  /// मॉक खिड़की बंद होने में बचा समय (खुली हो तो)
  static Duration? mockTimeLeft(DateTime now) {
    if (!mockWindowOpen(now)) return null;
    return DateTime(now.year, now.month, now.day, mockCloseHour).difference(now);
  }

  /// अगला लीडरबोर्ड अपडेट: सोमवार 18:00
  static DateTime nextLeaderboardRefresh(DateTime now) {
    var d = DateTime(now.year, now.month, now.day, leaderboardHour);
    while (d.weekday != DateTime.monday || !d.isAfter(now)) {
      d = DateTime(d.year, d.month, d.day + 1, leaderboardHour);
    }
    return d;
  }

  /// किस रविवार कौन-सा मॉक: पहले PRAHAR मॉक (क्रम से), फिर PYQ पेपर (नए पहले); सूची ख़त्म होने पर दोहराव।
  static MockMeta? weeklyMock(List<MockMeta> mocks, DateTime sunday) {
    if (mocks.isEmpty) return null;
    final weeks = dateOnly(sunday).difference(epochSunday).inDays ~/ 7;
    return mocks[weeks % mocks.length];
  }

  /// छूटे मॉक: [since] (प्रोफ़ाइल बनी) के बाद के वे रविवार जिनकी खिड़की बंद हो चुकी और मॉक नहीं दिया।
  /// सबसे नया पहले, अधिकतम [limit]।
  static List<DateTime> missedSundays(DateTime now, DateTime since, bool Function(String weekKey) attempted, {int limit = 4}) {
    final out = <DateTime>[];
    var s = weekSunday(now);
    if (!(now.weekday == DateTime.sunday && now.hour >= mockCloseHour)) s = s.subtract(const Duration(days: 7));
    final start = dateOnly(since);
    while (!s.isBefore(start) && out.length < limit) {
      if (!attempted(dayKey(s))) out.add(s);
      s = s.subtract(const Duration(days: 7));
    }
    return out;
  }
}
