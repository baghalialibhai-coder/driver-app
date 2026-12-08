import 'package:country_phone_validator/country_phone_validator.dart';
import 'package:get/get.dart';

import 'package:e_taxi/core/api/exception/app_exception.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/utils/log_utils.dart';

final RegExp _emailRegex = RegExp(
  r'^[a-zA-Z0-9]+(\.[a-zA-Z0-9]+)*@'
  r'[a-zA-Z0-9]+(\.[a-zA-Z0-9]+)+$',
);

final RegExp _passwordRegex = RegExp(
  r'^(?=.*[A-Z])(?=.*[a-z])(?=.*\d)(?=.*[^\w\s]).{6,}$',
);

extension Validator on String {
  bool isValidEmail() {
    if (isEmpty) {
      showError(AppString.pleaseEnterYourEmailAddress.tr);
      return false;
    } else if (!_emailRegex.hasMatch(this)) {
      showError(AppString.emailAddressIsInvalid.tr);
      return false;
    }
    return true;
  }

  bool isValidPassword() {
    if (isEmpty) {
      showError(AppString.pleaseEnterYourPassword.tr);
      return false;
    } else if (length < 6) {
      showError(AppString.passwordLengthMustBeAtLeast6CharacterLong.tr);
      return false;
    } else if (!_passwordRegex.hasMatch(this)) {
      showError(
        AppString.passwordShouldContainUpperLowerDigitAndSpecialCharacter.tr,
      );
      return false;
    }
    return true;
  }

  bool isValidConfirmPassword(String firstPassword) {
    if (isEmpty) {
      showError(AppString.pleaseEnterYourConfirmPassword.tr);
      return false;
    } else if (firstPassword != this) {
      showError(AppString.passwordDoesNotMatch.tr);
      return false;
    }
    return true;
  }

  bool textDataIsNotValid(String errorMsg) {
    if (isEmpty) {
      showError(errorMsg);
      return true;
    }
    return false;
  }

  bool phoneValid(String phoneNumber, String dialCode) {
    bool valid = CountryUtils.validatePhoneNumber(phoneNumber, dialCode);

    LogUtils.printAction("VALIDAT::$valid ::$phoneNumber $dialCode");

    if (valid) {
      return true;
    } else {
      showError(AppString.pleaseEnterValidMobileNumber.tr);
      return false;
    }
  }
}

void showError(String message) {
  AppException(errorCode: 0, message: message).show();
}
