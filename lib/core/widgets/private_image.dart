import 'package:material_ui/material_ui.dart';

import '../network/file_links.dart';

/// Kayittaki dosya URL'ini gosterir. Ozel dosyalarda (API /files tabani)
/// once kisa omurlu link alinir; herkese acik URL dogrudan yuklenir.
/// Yukleme hatasinda link onbellekten dusurulur, bir sonraki build yeniler.
class PrivateImage extends StatelessWidget {
  const PrivateImage(this.url,
      {super.key, this.width, this.height, this.fit, this.errorBuilder});

  final String url;
  final double? width;
  final double? height;
  final BoxFit? fit;
  final ImageErrorWidgetBuilder? errorBuilder;

  Widget _img(String src) => Image.network(
        src,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (ctx, err, st) {
          FileLinks.instance.invalidate(url);
          return errorBuilder?.call(ctx, err, st) ??
              SizedBox(width: width, height: height);
        },
      );

  @override
  Widget build(BuildContext context) {
    if (!FileLinks.isPrivate(url)) return _img(url);
    return FutureBuilder<String>(
      future: FileLinks.instance.resolve(url),
      builder: (ctx, snap) {
        if (snap.hasError) {
          return errorBuilder?.call(ctx, snap.error!, snap.stackTrace) ??
              SizedBox(width: width, height: height);
        }
        if (!snap.hasData) {
          return SizedBox(
            width: width,
            height: height,
            child: const Center(
                child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))),
          );
        }
        return _img(snap.data!);
      },
    );
  }
}
