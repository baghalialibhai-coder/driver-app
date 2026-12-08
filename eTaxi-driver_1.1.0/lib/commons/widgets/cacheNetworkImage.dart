import 'package:cached_network_image/cached_network_image.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:skeletonizer/skeletonizer.dart';

import 'package:e_taxi/core/constants/assets.dart';

class NetworkImageWidget extends StatelessWidget {
  const NetworkImageWidget({
    this.errorImage,
    this.boxFit = BoxFit.cover,
    this.ht,
    this.wt,
    required this.image,
    required this.radius,
    super.key,
  });

  final String image;
  final double? ht;
  final double? wt;
  final BoxFit boxFit;
  final String? errorImage;
  final double radius;

  Widget _fallbackImage() => errorImage != null
      ? CustomImage(image: errorImage!, ht: ht, wt: wt, fit: BoxFit.cover)
      : CustomImage(image: IconAsset.placeHolder, ht: ht, wt: wt);

  Widget _loadingPlaceholder() => Skeletonizer(
    enabled: true,
    child: Container(height: ht, width: wt, color: AppColors.whiteColor),
  );

  @override
  Widget build(BuildContext context) {
    final imageUrl = Utils.resolveImageUrl(image);
    if (imageUrl.isEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: _fallbackImage(),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: imageUrl.contains(".svg")
          ? SvgPicture.network(
              imageUrl,
              height: ht,
              width: wt,
              fit: boxFit,
              colorMapper: BrandColorMapper(
                AppColors.mainPrimaryColor,
                AppColors.primaryContainer,
              ),
              errorBuilder: (context, url, error) => _fallbackImage(),
              placeholderBuilder: (context) => _loadingPlaceholder(),
            )
          : CachedNetworkImage(
              imageUrl: imageUrl,
              height: ht,
              width: wt,
              fit: boxFit,
              errorWidget: (context, url, error) => _fallbackImage(),
              placeholder: (context, url) => _loadingPlaceholder(),
            ),
    );
  }
}
