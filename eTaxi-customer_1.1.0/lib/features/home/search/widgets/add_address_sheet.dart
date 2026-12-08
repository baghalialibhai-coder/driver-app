import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:e_taxi/commons/widgets/custom_textfeild.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/routes/navigation.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/features/home/common/controller/home_controller.dart';
import 'package:e_taxi/features/home/common/widgets/app_dialog.dart';
import 'package:e_taxi/features/home/search/widgets/suggestion_address_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

/// Bottom sheet that saves a new address: a name and a place picked from
/// search.
class AddAddressSheet extends StatefulWidget {
  const AddAddressSheet({super.key});

  static void show() =>
      AppDialog.commonBottomSheetWidget(child: const AddAddressSheet());

  @override
  State<AddAddressSheet> createState() => _AddAddressSheetState();
}

class _AddAddressSheetState extends State<AddAddressSheet> {
  final homeController = Get.find<HomeController>();

  final TextEditingController nameController = TextEditingController();

  final TextEditingController locationController = TextEditingController();

  /// Text of the location field.
  final RxString _query = "".obs;

  String _placeId = "";

  @override
  void dispose() {
    homeController.closeDebounce();
    nameController.dispose();
    locationController.dispose();
    super.dispose();
  }

  Future<void> _onSave() async {
    if (nameController.text.trim().length < 3) {
      AppSnackBar.showErrorSnackBar(
        message: AppString.addressNameTooShort.tr,
        isError: true,
      );
      return;
    }
    if (_placeId.isEmpty) {
      AppSnackBar.showErrorSnackBar(
        message: AppString.pleaseSelectLocation.tr,
        isError: true,
      );
      return;
    }
    FocusScope.of(context).unfocus();
    final saved = await homeController.addAddress(
      _placeId,
      nameController.text.trim(),
    );
    if (saved) {
      Future.delayed(Duration(milliseconds: 50), () {
        Navigation.pop();
        AppSnackBar.showErrorSnackBar(message: AppString.addressSaved.tr);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CommonText(
            string: AppString.addAddress.tr,
            fontSize: 16.sp,
            fontWeight: FontWeight.w600,
          ),
          16.verticalSpace,
          CustomTextField(
            title: AppString.name.tr,
            controller: nameController,
            hintText: AppString.addressNameHint.tr,
          ),
          8.verticalSpace,
          CustomTextField(
            title: AppString.location.tr,
            controller: locationController,
            hintText: AppString.addressLocationHint.tr,
            onChanged: (value) {
              _query.value = value;
              homeController.userSearchPlace(value);
            },
          ),
          16.verticalSpace,
          Obx(() {
            final results = homeController.searchList;
            if (results.isEmpty) {
              return homeController.hasNoResultsFor(_query.value)
                  ? Padding(
                      padding: EdgeInsets.only(bottom: 16.h),
                      child: CommonText(
                        string: AppString.noPlacesFound.tr,
                        fontSize: 14.sp,
                        color: AppColors.textCaptionColor,
                      ),
                    )
                  : SizedBox.shrink();
            }
            return SizedBox(
              height: 270.h,
              child: ListView.separated(
                shrinkWrap: true,
                physics: NeverScrollableScrollPhysics(),
                separatorBuilder: (context, index) =>
                    Divider(color: AppColors.textFieldBorderColor),
                padding: EdgeInsets.zero,
                itemCount: results.length > 4 ? 4 : results.length,
                itemBuilder: (context, index) {
                  final data = results[index];
                  return SuggestionAddressWidget(
                    title: data.title,
                    subTitle: data.description ?? "",
                    onTap: () {
                      _placeId = data.placeId ?? "";
                      locationController.text = data.description ?? "";
                    },
                  );
                },
              ),
            );
          }),
          CustomButton(text: AppString.addNewAddress.tr, onTap: _onSave),
        ],
      ),
    );
  }
}
