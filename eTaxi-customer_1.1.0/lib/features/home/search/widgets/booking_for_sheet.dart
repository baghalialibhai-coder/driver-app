import 'dart:io';

import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/common_widget.dart';
import 'package:e_taxi/commons/widgets/radio_dot.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:e_taxi/commons/widgets/custom_textfeild.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/features/home/common/controller/home_controller.dart';
import 'package:e_taxi/features/home/common/widgets/app_dialog.dart';
import 'package:e_taxi/utils/validation_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

/// "For me" chip in the header; opens [BookingForSheet].
class BookingForChip extends StatelessWidget {
  const BookingForChip({super.key, required this.selectedUserNameIndex});

  final RxInt selectedUserNameIndex;

  @override
  Widget build(BuildContext context) {
    final homeController = Get.find<HomeController>();
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => BookingForSheet.show(selectedUserNameIndex),
      child: Container(
        height: 32.h,
        padding: EdgeInsetsDirectional.only(start: 12.w, end: 9.w),
        decoration: BoxDecoration(
          color: AppColors.surfaceGrey,
          borderRadius: BorderRadius.circular(99.r),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4.w,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 90.w),
              child: Obx(
                () => CommonText(
                  string: homeController.userNameList.isEmpty
                      ? AppString.forMe.tr
                      : homeController
                                .userNameList[selectedUserNameIndex.value]
                                .name ??
                            "",
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w500,
                  color: AppColors.woodsmoke,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            CustomImage(image: IconAsset.chevronDown, ht: 13.w, wt: 13.w),
          ],
        ),
      ),
    );
  }
}

/// Picks who the ride is booked for, with a link to add a new contact.
class BookingForSheet extends StatelessWidget {
  const BookingForSheet({super.key, required this.selectedUserNameIndex});

  final RxInt selectedUserNameIndex;

  static void show(RxInt selectedUserNameIndex) =>
      AppDialog.commonBottomSheetWidget(
        child: BookingForSheet(selectedUserNameIndex: selectedUserNameIndex),
      );

  @override
  Widget build(BuildContext context) {
    final homeController = Get.find<HomeController>();
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          8.verticalSpace,
          CommonText(
            string: AppString.bookingForRide.tr,
            fontWeight: FontWeight.w600,
            fontSize: 16.sp,
          ),
          Divider(color: AppColors.textFieldBorderColor),
          20.verticalSpace,
          Obx(() {
            // Read here, not in itemBuilder: items build after Obx stops
            // tracking, so the radios wouldn't update.
            final users = homeController.userNameList.toList();
            final selected = selectedUserNameIndex.value;
            return ListView.separated(
              padding: EdgeInsets.zero,
              separatorBuilder: (context, index) => 16.verticalSpace,
              itemCount: users.length,
              shrinkWrap: true,
              physics: NeverScrollableScrollPhysics(),
              itemBuilder: (context, index) => GestureDetector(
                onTap: () => selectedUserNameIndex.value = index,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    CommonText(string: users[index].name ?? ""),
                    RadioDot(selected: index == selected),
                  ],
                ),
              ),
            );
          }),
          Divider(color: AppColors.textFieldBorderColor),
          GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: AddContactSheet.show,
            child: Row(
              children: [
                CustomImage(image: IconAsset.contactPerson),
                8.horizontalSpace,
                CommonText(
                  string: AppString.addNewContact.tr,
                  color: AppColors.mainPrimaryColor,
                  fontSize: 16.sp,
                ),
              ],
            ),
          ),
          21.verticalSpace,
          Container(
            padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 14.w),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8.r),
              color: AppColors.whiteGrey,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.error_outline),
                6.horizontalSpace,
                Expanded(
                  child: CommonText(
                    string: AppString.contactNameNotSharedWithCaptain.tr,
                    fontSize: 14.sp,
                    softWrap: true,
                  ),
                ),
              ],
            ),
          ),
          80.verticalSpace,
          CustomButton(text: AppString.done.tr, onTap: Get.back),
        ],
      ),
    );
  }
}

/// Adds a contact (name, phone, optional photo) the ride can be booked for.
class AddContactSheet extends StatefulWidget {
  const AddContactSheet({super.key});

  static void show() =>
      AppDialog.commonBottomSheetWidget(child: const AddContactSheet());

  @override
  State<AddContactSheet> createState() => _AddContactSheetState();
}

class _AddContactSheetState extends State<AddContactSheet> {
  final TextEditingController nameController = TextEditingController();

  final TextEditingController phoneController = TextEditingController();

  final Rxn<XFile> image = Rxn<XFile>();

  @override
  void dispose() {
    nameController.dispose();
    phoneController.dispose();
    super.dispose();
  }

  void _onSubmit() {
    final name = nameController.text;
    final phone = phoneController.text;
    if (name.textDataIsNotValid(AppString.pleaseEnterName.tr)) return;
    if (!phone.phoneValid(phone, "+91")) return;
    Get.find<HomeController>().addUserName(
      name: name,
      phone: "+91$phone",
      imagePath: image.value?.path ?? "",
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CommonText(
          string: AppString.addContact.tr,
          fontSize: 22.sp,
          fontWeight: FontWeight.w500,
        ),
        16.verticalSpace,
        CustomTextField(
          title: AppString.name.tr,
          controller: nameController,
          hintText: AppString.enterName.tr,
        ),
        16.verticalSpace,
        CustomTextField(
          title: AppString.phoneNumber.tr,
          controller: phoneController,
          hintText: AppString.enterPhone.tr,
          keyboardType: TextInputType.phone,
          textinputformate: [FilteringTextInputFormatter.digitsOnly],
        ),
        16.verticalSpace,
        Obx(
          () => image.value == null
              ? CustomButton(
                  buttonColor: AppColors.textFieldBorderColor,
                  text: AppString.uploadFile.tr,
                  prefixIconWidget: CustomImage(
                    image: IconAsset.addCircle,
                    ht: 20.h,
                    wt: 20.h,
                  ).paddingOnly(right: 4.w),
                  onTap: () async {
                    final take = await CustomWidget.takeImage(
                      ImageSource.gallery,
                    );
                    if (take != null) image.value = take;
                  },
                )
              : SizedBox(
                  height: 100.h,
                  width: 100.h,
                  child: Stack(
                    alignment: Alignment.topRight,
                    children: [
                      Image.file(
                        File(image.value?.path ?? ""),
                        height: 100.h,
                        width: 110.w,
                        fit: BoxFit.cover,
                      ),
                      GestureDetector(
                        onTap: () => image.value = null,
                        child: Container(
                          height: 24.w,
                          width: 24.w,
                          decoration: BoxDecoration(
                            color: AppColors.whiteColor,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: CustomImage(image: IconAsset.close),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
        40.verticalSpace,
        CustomButton(onTap: _onSubmit, text: AppString.submit.tr),
        16.verticalSpace,
      ],
    );
  }
}
