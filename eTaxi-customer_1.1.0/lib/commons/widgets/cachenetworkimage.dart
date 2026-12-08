import 'package:cached_network_image/cached_network_image.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:skeletonizer/skeletonizer.dart';

class NetworkImageWidget extends StatelessWidget {
  const NetworkImageWidget({
    this.errorWidget,
    this.boxFit = BoxFit.cover,
    this.ht,
    this.wt,
    required this.image,
    this.displayName,
    this.radius = 0,
    super.key,
  });

  final String image;
  final double? ht;
  final double? wt;
  final BoxFit boxFit;
  final Widget? errorWidget;
  final String? displayName;
  final double radius;

  Widget _buildNameInitialAvatar() {
    return Container(
      height: ht,
      width: wt,
      decoration: BoxDecoration(
        color: AppColors.primaryContainer,
        borderRadius: BorderRadius.circular(radius),
      ),
      alignment: Alignment.center,
      child: Text(
        Utils.userProfileInitial(displayName),
        style: TextStyle(
          color: AppColors.mainPrimaryColor,
          fontSize: (ht ?? 40) * 0.4,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final resolvedImage = displayName != null
        ? Utils.userProfileImageUrl(image)
        : image;

    if (displayName != null && resolvedImage.isEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: _buildNameInitialAvatar(),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: resolvedImage.contains(".svg")
          ? SvgPicture.network(
              resolvedImage,
              height: ht,
              width: wt,
              fit: boxFit,

              errorBuilder: (context, url, error) =>
                  errorWidget ??
                  (displayName != null
                      ? _buildNameInitialAvatar()
                      : CustomImage(
                          image: IconAsset.placeHolder,
                          ht: ht,
                          wt: wt,
                        )),
              placeholderBuilder: (context) => Skeletonizer(
                enabled: true,
                child: Container(
                  height: ht,
                  width: wt,
                  color: AppColors.whiteColor,
                ),
              ),
            )
          : CachedNetworkImage(
              imageUrl: resolvedImage,
              height: ht,
              width: wt,
              fit: boxFit,
              errorWidget: (context, url, error) =>
                  errorWidget ??
                  (displayName != null
                      ? _buildNameInitialAvatar()
                      : CustomImage(
                          image: IconAsset.placeHolder,
                          ht: ht,
                          wt: wt,
                        )),
              placeholder: (context, url) => Skeletonizer(
                enabled: true,
                child: Container(
                  height: ht,
                  width: wt,
                  color: AppColors.whiteColor,
                ),
              ),
            ),
    );
  }
}
