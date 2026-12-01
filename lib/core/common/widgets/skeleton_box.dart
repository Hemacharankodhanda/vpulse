import 'package:flutter/material.dart';
import '../../theme/radii.dart';
import 'shimmer_skeleton.dart';

/// Content-shaped shimmer skeleton loader.
class SkeletonBox extends StatelessWidget {
  final double? width;
  final double height;
  final BorderRadius borderRadius;

  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.borderRadius = AppRadii.innerBorder,
  });

  const SkeletonBox.circle({
    super.key,
    required double size,
  })  : width = size,
        height = size,
        borderRadius = const BorderRadius.all(Radius.circular(999));

  @override
  Widget build(BuildContext context) {
    return ShimmerSkeleton(
      width: width,
      height: height,
      borderRadius: borderRadius,
    );
  }
}
