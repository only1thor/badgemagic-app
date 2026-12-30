/// Turns a message into a name for the badge, so that saving doesn't have to
/// ask for one. Returns [fallback] if the message has no usable text.
String suggestBadgeName(String message, {required String fallback}) {
  const maxLength = 40;
  final name = message
      .replaceAll(RegExp(r'<<\d+>>'), ' ')
      // Screen breaks, and characters that some file systems don't accept.
      .replaceAll(RegExp(r'[|/\\:*?"<>\x00-\x1f]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  final short = name.length > maxLength ? name.substring(0, maxLength) : name;
  // Windows drops dots and spaces at the end of a file name.
  final clean = short.replaceAll(RegExp(r'[. ]+$'), '');
  return clean.isEmpty ? fallback : clean;
}
