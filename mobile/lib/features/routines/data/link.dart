/// A link the importer can read: TikTok, YouTube or Instagram, over https.
bool isWorkoutLink(String text) {
  final uri = Uri.tryParse(text.trim());
  if (uri == null || uri.scheme != 'https') return false;
  final host = uri.host.toLowerCase().replaceFirst(
    RegExp(r'^(www|m|vm|vt)\.'),
    '',
  );
  return const {
    'tiktok.com',
    'youtube.com',
    'youtu.be',
    'instagram.com',
  }.contains(host);
}
