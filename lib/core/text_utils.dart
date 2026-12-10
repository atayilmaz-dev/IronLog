final RegExp _blockTag = RegExp(
  r'</?(p|br|li|ol|ul|div|h[1-6])\b[^>]*>',
  caseSensitive: false,
);
final RegExp _anyTag = RegExp(r'<[^>]*>');
final RegExp _spaces = RegExp(r'[ \t]+');
final RegExp _blankLines = RegExp(r'\n\s*\n+');

const Map<String, String> _entities = {
  '&nbsp;': ' ',
  '&amp;': '&',
  '&lt;': '<',
  '&gt;': '>',
  '&quot;': '"',
  '&#39;': "'",
  '&apos;': "'",
};

/// Converts an HTML snippet from the API into readable plain text.
/// Returns an empty string for null or blank input.
String stripHtml(String? html) {
  if (html == null || html.trim().isEmpty) return '';
  var text = html.replaceAll(_blockTag, '\n').replaceAll(_anyTag, '');
  _entities.forEach((entity, char) => text = text.replaceAll(entity, char));
  text = text
      .split('\n')
      .map((line) => line.replaceAll(_spaces, ' ').trim())
      .join('\n')
      .replaceAll(_blankLines, '\n');
  return text.trim();
}
