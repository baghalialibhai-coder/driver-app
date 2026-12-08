import 'package:e_taxi/commons/widgets/app_snackbar.dart';

class AppException implements Exception {
  final String message;
  final String? tag;
  final int errorCode;

  AppException({required this.message, required this.errorCode, this.tag});

  @override
  String toString() {
    return "${errorCode.toString()} : ${tag ?? 'No Tag'} : $message";
  }

  void show() {
    AppSnackBar.showErrorSnackBar(message: message, isError: true);
  }
}
