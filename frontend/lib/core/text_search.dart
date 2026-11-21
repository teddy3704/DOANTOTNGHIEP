/// Accent-insensitive search for Vietnamese text: "toan roi rac" finds "Toán rời rạc".
library;

const _folds = {
  'a': 'àáạảãâầấậẩẫăằắặẳẵ',
  'e': 'èéẹẻẽêềếệểễ',
  'i': 'ìíịỉĩ',
  'o': 'òóọỏõôồốộổỗơờớợởỡ',
  'u': 'ùúụủũưừứựửữ',
  'y': 'ỳýỵỷỹ',
  'd': 'đ',
};

final Map<String, String> _map = {
  for (final e in _folds.entries)
    for (final ch in e.value.split('')) ch: e.key,
};

/// Lower case, accents removed, whitespace collapsed.
String foldSearch(String value) {
  final buffer = StringBuffer();
  for (final ch in value.toLowerCase().split('')) {
    buffer.write(_map[ch] ?? ch);
  }
  return buffer
      .toString()
      // Decomposed input (base letter + combining mark) folds too.
      .replaceAll(RegExp('[̀-ͯ]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// True when every word of [query] occurs in one of [fields] (accent-insensitive). Empty query matches.
bool matchesSearch(String query, Iterable<String?> fields) {
  final words = foldSearch(query).split(' ').where((w) => w.isNotEmpty);
  if (words.isEmpty) return true;
  final text = foldSearch(fields.whereType<String>().join(' '));
  return words.every(text.contains);
}
