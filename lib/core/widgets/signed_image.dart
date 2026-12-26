import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// Displays a private storage image via a short-lived signed URL.
class SignedImage extends StatelessWidget {
  const SignedImage({
    super.key,
    required this.signedUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.fallbackIcon = Icons.medication_outlined,
    this.borderRadius,
  });

  final String? signedUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final IconData fallbackIcon;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final placeholder = Container(
      width: width,
      height: height,
      color: scheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Icon(fallbackIcon, color: scheme.onSurfaceVariant),
    );

    final url = signedUrl;
    Widget content;
    if (url == null || url.isEmpty) {
      content = placeholder;
    } else {
      content = CachedNetworkImage(
        imageUrl: url,
        width: width,
        height: height,
        fit: fit,
        placeholder: (context, _) => placeholder,
        errorWidget: (context, _, _) => placeholder,
      );
    }

    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius!, child: content);
    }
    return content;
  }
}
