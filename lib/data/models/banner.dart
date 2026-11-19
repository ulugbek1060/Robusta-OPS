/// A picture in the home screen's banner row (docs/banners.md in robusta-web).
/// Image only; `image` is already the one for the app's language.
class HomeBanner {
  const HomeBanner({required this.id, required this.image, this.alt = ''});

  final String id;

  /// A server path such as `/uploads/abc.webp`; resolve with `ApiConfig.resolveImage`.
  final String image;

  /// Read out by screen readers, never drawn.
  final String alt;

  factory HomeBanner.fromJson(Map<String, dynamic> j) => HomeBanner(
    id: j['id'] as String? ?? '',
    image: j['image'] as String? ?? '',
    alt: j['alt'] as String? ?? '',
  );
}
