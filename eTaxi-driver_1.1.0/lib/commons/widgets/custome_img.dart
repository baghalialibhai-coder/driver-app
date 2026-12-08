import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class CustomImage extends StatelessWidget {
  const CustomImage({
    required this.image,
    this.ht,
    this.fit,
    this.wt,
    this.color,
    super.key,
  });

  final String image;
  final double? ht;
  final double? wt;
  final BoxFit? fit;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return image.contains(".svg")
        ? SvgPicture.asset(
            image,
            width: wt,
            height: ht,
            fit: fit ?? BoxFit.cover,
            colorFilter: color != null
                ? ColorFilter.mode(color!, BlendMode.srcIn)
                : null,
            colorMapper: color == null
                ? BrandColorMapper(
                    AppColors.mainPrimaryColor,
                    AppColors.primaryContainer,
                  )
                : null,
          )
        : Image.asset(
            image,
            height: ht,
            width: wt,
            fit: fit ?? BoxFit.cover,
            color: color,
          );
  }
}

class BrandColorMapper extends ColorMapper {
  const BrandColorMapper(this.primary, this.container);

  final Color primary;
  final Color container;

  static const Color _legacyPrimary = Color(0xFFF1A309);
  static const Color _legacyPrimaryAlt = Color(0xFFFFAC00);
  static const Color _legacyContainer = Color(0xFFFEF4E1);

  @override
  Color substitute(
    String? id,
    String elementName,
    String attributeName,
    Color color,
  ) {
    if (color == _legacyPrimary || color == _legacyPrimaryAlt) {
      return primary;
    }
    if (color == _legacyContainer) {
      return container;
    }
    return color;
  }

  @override
  bool operator ==(Object other) {
    return other is BrandColorMapper &&
        other.primary == primary &&
        other.container == container;
  }

  @override
  int get hashCode => Object.hash(primary, container);
}
