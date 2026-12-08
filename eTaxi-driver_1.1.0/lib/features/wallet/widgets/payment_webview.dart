import 'package:e_taxi/utils/log_utils.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'package:e_taxi/commons/widgets/appbar.dart';
import 'package:e_taxi/core/constants/api_constants.dart';

class PaymentWebViewScreen extends StatefulWidget {
  final String webUrl;

  const PaymentWebViewScreen({required this.webUrl, super.key});

  @override
  State<PaymentWebViewScreen> createState() => _PaymentWebViewScreenState();
}

class _PaymentWebViewScreenState extends State<PaymentWebViewScreen> {
  late WebViewController webViewController;

  bool inside = false;

  /// Gateway return URLs that close this screen. They only show a result
  /// page, so callers verify the payment with the backend afterwards.
  /// Razorpay and Stripe redirect only on success (on failure they stay on
  /// their page, and cancel is the back button); Paytm posts to its callback
  /// for success, failure and cancel.
  static const _closeUrls = [
    "${ApiConstants.domain}/api/payments/razorpay/callback",
    "${ApiConstants.domain}/api/payments/stripe/success",
    "${ApiConstants.domain}/api/payments/paytm/callback",
  ];

  @override
  void initState() {
    super.initState();
    webViewController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (int progress) {
          },
          onPageStarted: (String url) {
            if (!inside && _closeUrls.any(url.startsWith)) {
              inside = true;
              Get.back(result: true);
            }
            LogUtils.printAction("URL:::$url");
          },
          onPageFinished: (String url) {},
          onHttpError: (HttpResponseError error) {},
          onWebResourceError: (WebResourceError error) {},
          onNavigationRequest: (NavigationRequest request) {
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.webUrl));
  }

  @override
  Widget build(BuildContext context) {
    // The app bar's back button is how the driver cancels: Razorpay and
    // Stripe don't redirect on cancel, and iOS has no system back button.
    return Scaffold(
      appBar: const CustomAppBar(),
      body: SafeArea(
        child: Center(child: WebViewWidget(controller: webViewController)),
      ),
    );
  }
}
