/// 23/11: plain-language wording for the rule-based watch level (owner: no "bị cộng điểm" / "+30").
/// The numbers stay available in "Cách tính" and in docs/BANG_CHI_SO_23-11.md.
library;

/// How much one reason weighs, said in words instead of "+30".
String impactLabel(int points) => points >= 30
    ? 'Ảnh hưởng nhiều'
    : points >= 15
    ? 'Ảnh hưởng vừa'
    : 'Ảnh hưởng ít';

/// "Chỉ số cần chú ý 65/100" — the 0–100 sum of the rules, named as an indicator, not a mark.
String watchIndexText(int score) => 'Chỉ số cần chú ý $score/100';

/// "Nhiều" / "Vừa" / "Ít" — the short form for table cells.
String impactShort(int points) => points >= 30
    ? 'Nhiều'
    : points >= 15
    ? 'Vừa'
    : 'Ít';
