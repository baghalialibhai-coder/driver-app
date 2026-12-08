import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/utils/utils.dart';
import 'package:e_taxi/commons/widgets/appbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:webview_flutter/webview_flutter.dart';

class WebviewScreen extends StatefulWidget {
  const WebviewScreen({required this.webUrl, super.key});

  final String webUrl;

  @override
  State<WebviewScreen> createState() => _WebviewScreenState();
}

class _WebviewScreenState extends State<WebviewScreen> {
  late WebViewController webViewController;

  static const _pageTitles = {
    'about-us': AppString.aboutUs,
    'terms-conditions': AppString.termOfService,
    'privacy-policy': AppString.privacyPolicy,
    'contact-us': AppString.contactUS,
  };

  @override
  void initState() {
    super.initState();
    final loadUrl = Utils.urlWithSavedLanguage(widget.webUrl);
    webViewController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (int progress) {},
          onPageStarted: (String url) {},
          onPageFinished: (String url) {
            isLoading.value = false;
          },
          onHttpError: (HttpResponseError error) {
            isLoading.value = false;
          },
          onWebResourceError: (WebResourceError error) {
            isLoading.value = false;
          },
          onNavigationRequest: (NavigationRequest request) {
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse(loadUrl));
  }

  String get _appBarTitle {
    final path = Uri.tryParse(widget.webUrl)?.path ?? '';
    for (final entry in _pageTitles.entries) {
      if (path.contains(entry.key)) return entry.value.tr;
    }
    return '';
  }

  RxBool isLoading = true.obs;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.whiteColor,
      appBar: CustomAppBar(
        centerTitle: false,
        automaticallyImplyLeading: true,
        title: _appBarTitle,
      ),
      body: SafeArea(
        child: Obx(
          () => isLoading.value
              ? Center(child: CircularProgressIndicator())
              : WebViewWidget(controller: webViewController),
        ),
      ),
    );
  }
}
