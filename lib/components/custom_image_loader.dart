import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

class CustomImageLoader extends StatelessWidget {
  final String imageUrl;
  final double? width;
  final double? height;
  final BoxFit? fit;
  final BorderRadius borderRadius;
  final VoidCallback? onTap; // Optional onTap callback

  const CustomImageLoader({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius = const BorderRadius.all(Radius.circular(0)),
    this.onTap, // Add onTap parameter
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap, // Trigger callback only if it's provided
      child: SizedBox(
        width: width,
        height: height,
        child: ClipRRect(
          borderRadius: borderRadius,
          child: CachedNetworkImage(
            imageUrl: imageUrl,
            placeholder: (context, url) => Shimmer.fromColors(
              enabled: true,
              direction: ShimmerDirection.ltr,
              period: const Duration(seconds: 10),
              baseColor: Colors.blueGrey[300]!,
              highlightColor: Colors.blueGrey[100]!,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  borderRadius: borderRadius,
                  image: const DecorationImage(
                    image: AssetImage('assets/images/ph.png'), // Your placeholder image
                    fit: BoxFit.contain, // Ensure it fills the space
                  ),
                ),
              ),
            ),
            errorWidget: (context, url, error) => const Icon(Icons.error),
            fit: fit,
            fadeInDuration: const Duration(milliseconds: 500),
            fadeOutDuration: const Duration(milliseconds: 500),
            filterQuality: FilterQuality.low,
          ),
        ),
      ),
    );
  }
}
