import 'package:e_taxi/features/auth/controller/auth_controller.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/constants.dart';
import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custom_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:pin_code_fields/pin_code_fields.dart';
import 'package:sms_autofill/sms_autofill.dart';

import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/utils/log_utils.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';

class OtpverifyScreen extends StatefulWidget {
  const OtpverifyScreen({super.key});

  @override
  State<OtpverifyScreen> createState() => _OtpverifyScreenState();
}

class _OtpverifyScreenState extends State<OtpverifyScreen> with CodeAutoFill {
  final _authController = Get.put(AuthController());

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      _authController.startTimer();
      listenForCode1();
    });
  }

  Future<void> listenForCode1() async {
    await SmsAutoFill().unregisterListener();
    await SmsAutoFill().listenForCode();
  }

  @override
  void dispose() {
    SmsAutoFill().unregisterListener();
    _otpController.dispose();
    super.dispose();
  }

  String otpenter = "";

  final PinInputController _otpController = PinInputController();

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarBrightness: Brightness.light,
        statusBarColor: AppColors.transparent,
        statusBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: AppColors.whiteGrey,
        body: Stack(
          alignment: AlignmentGeometry.center,
          children: [
            Column(
              mainAxisAlignment: MainAxisAlignment.center,

              children: [
                PinFieldAutoFill(
                  currentCode: otpenter,
                  codeLength: Constants.otpLength,
                  decoration: BoxLooseDecoration(
                    strokeColorBuilder: FixedColorBuilder(
                      AppColors.textFieldBorderColor,
                    ),
                    bgColorBuilder: FixedColorBuilder(AppColors.whiteColor),
                    textStyle: TextStyle(
                      fontSize: 18.sp,
                      fontWeight: FontWeight.w500,
                      color: AppColors.titleTextColor,
                    ),
                  ),
                  cursor: Cursor(
                    color: AppColors.mainPrimaryColor,
                    width: 2,
                    enabled: true,
                  ),
                  onCodeChanged: (code) {
                    LogUtils.printAction("onCodeChanged $code");
                    otpenter = code.toString();
                    // Show the auto-filled SMS code in the visible field.
                    if (otpenter.length == Constants.otpLength)
                      _otpController.text = otpenter;
                  },
                  onCodeSubmitted: (val) {
                    LogUtils.printAction("onCodeSubmitted $val");
                  },
                ),
              ],
            ),
            Positioned.fill(
              child: SafeArea(
                child: ColoredBox(
                  color: AppColors.whiteGrey,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16.w),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(height: MediaQuery.of(context).padding.top),

                        GestureDetector(
                          onTap: () {
                            Get.back();
                          },
                          child: Container(
                            width: 40.h,
                            height: 40.h,
                            decoration: BoxDecoration(
                              color: AppColors.whiteColor,
                              borderRadius: BorderRadius.circular(20.r),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.blackColor.withValues(
                                    alpha: 0.1,
                                  ),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            alignment: Alignment.center,
                            child: CustomImage(image: IconAsset.arrowLeftIcon),
                          ),
                        ),
                        30.verticalSpace,

                        CommonText(
                          string: AppString.otpVerification.tr,
                          fontWeight: FontWeight.w500,
                          fontSize: 22.sp,
                        ),
                        16.verticalSpace,
                        CommonText(
                          string: AppString.weSendConfirmation.tr,
                          fontSize: 16.sp,
                          color: AppColors.textPrimaryColor,
                        ),
                        CommonText(
                          string: AppString.codeTo.tr,
                          fontSize: 16.sp,
                          color: AppColors.textPrimaryColor,
                        ),
                        CommonText(
                          string:
                              "${_authController.countryCode.value} ${_authController.phoneController.text}",
                          fontSize: 16.sp,
                          color: AppColors.textPrimaryColor,
                        ),

                        48.verticalSpace,

                        MaterialPinField(
                          length: Constants.otpLength,
                          pinController: _otpController,
                          keyboardType: TextInputType.number,
                          autoDismissKeyboard: true,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          theme: MaterialPinTheme(
                            shape: MaterialPinShape.outlined,
                            cellSize: const Size(45, 55),
                            borderRadius: BorderRadius.circular(8),
                            fillColor: AppColors.whiteColor,
                            focusedFillColor: AppColors.whiteColor,
                            filledFillColor: AppColors.whiteColor,
                            borderColor: AppColors.textFieldBorderColor,
                            focusedBorderColor: AppColors.mainPrimaryColor,
                            filledBorderColor: AppColors.textFieldBorderColor,
                            entryAnimation: MaterialPinAnimation.fade,
                            animationDuration: const Duration(
                              milliseconds: 200,
                            ),
                          ),
                          onChanged: (value) {
                            otpenter = value;
                          },
                          onCompleted: (value) {
                            debugPrint("OTP Completed: $value");
                          },
                        ),
                        48.verticalSpace,

                        CustomButton(
                          text: AppString.confirmOtp.tr,
                          onTap: () async {
                            if (otpenter.length != Constants.otpLength) {
                              AppSnackBar.showErrorSnackBar(
                                message: AppString.enterTheOtp.tr,
                              );
                              return;
                            }

                            _authController.verifyPhoneOtp(otpenter);
                          },
                        ),
                        16.verticalSpace,

                        Obx(
                          () => Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              GestureDetector(
                                onTap: () async {
                                  if (_authController.timeSec.value == 0) {
                                    await listenForCode1();
                                    _authController.requestPhoneOtp(
                                      isResend: true,
                                    );
                                  }
                                },
                                child: CommonText(
                                  string: _authController.timeSec.value == 0
                                      ? AppString.resendCode.tr
                                      : AppString.resendCodeIn.tr,
                                  fontSize: 14.sp,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.titleTextColor,
                                ),
                              ),
                              Obx(
                                () => _authController.timeSec.value == 0
                                    ? SizedBox.shrink()
                                    : CommonText(
                                        string:
                                            "${timeString(time: _authController.timeSec.value)} ${AppString.sec.tr}",
                                        fontSize: 14.sp,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.mainPrimaryColor,
                                      ),
                              ),
                            ],
                          ),
                        ),

                        39.verticalSpace,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String timeString({required int time}) {
    final minute = (time ~/ 60);
    final second = (time % 60);
    String sec = second.toString();
    if (second < 10) {
      sec = "0$sec";
    }

    return "0$minute:$sec";
  }

  @override
  void codeUpdated() {}
}
