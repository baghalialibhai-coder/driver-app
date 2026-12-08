import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';

class _AppBrandColorMapper extends ColorMapper {
  const _AppBrandColorMapper();

  static const int _assetPrimary = 0xFFF1A309;
  static const int _assetPrimaryContainer = 0xFFFEF4E1;

  @override
  Color substitute(
    String? id,
    String elementName,
    String attributeName,
    Color color,
  ) {
    final argb = color.toARGB32();
    if (argb == _assetPrimary) {
      return AppColors.mainPrimaryColor;
    }
    if (argb == _assetPrimaryContainer) {
      return AppColors.primaryContainer;
    }
    return color;
  }
}

class CustomImage extends StatelessWidget {
  const CustomImage({
    super.key,
    required this.image,
    this.ht,
    this.wt,
    this.fit,
    this.color,
  });

  final String image;
  final double? ht;
  final double? wt;
  final BoxFit? fit;


  final Color? color;

  bool get _hasOpaqueTint => color != null && color!.a > 0;

  @override
  Widget build(BuildContext context) {
    if (image.contains('.svg')) {
      return SvgPicture.asset(
        image,
        width: wt,
        height: ht,
        fit: fit ?? BoxFit.cover,
        key: ValueKey(
          '${image}_${color?.toARGB32()}_${AppColors.mainPrimaryColor.toARGB32()}',
        ),
        colorMapper: _hasOpaqueTint ? null : const _AppBrandColorMapper(),
        colorFilter: _hasOpaqueTint
            ? ColorFilter.mode(color!, BlendMode.srcIn)
            : null,
      );
    }

    return Image.asset(
      image,
      height: ht,
      width: wt,
      fit: fit ?? BoxFit.cover,
      color: _hasOpaqueTint ? color : null,
    );
  }
}
