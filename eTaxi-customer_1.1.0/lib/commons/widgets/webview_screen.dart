import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/commons/widgets/appbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'package:e_taxi/utils/utils.dart';

class WebviewScreen extends StatelessWidget {
  const WebviewScreen({required this.webUrl, super.key});

  final String webUrl;

  static const _pageTitles = {
    'about-us': AppString.aboutUs,
    'terms-conditions': AppString.termsCondition,
    'privacy-policy': AppString.privacyPolicy,
    'contact-us': AppString.contactUS,
  };

  String get _appBarTitle {
    final path = Uri.tryParse(webUrl)?.path ?? '';
    for (final entry in _pageTitles.entries) {
      if (path.contains(entry.key)) return entry.value.tr;
    }
    return '';
  }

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
        bottom: Utils().checkPlatForm,
        child: AppWebView(url: webUrl),
      ),
    );
  }
}

/// Loads [url] (with the saved language added) and shows a spinner until
/// the page has finished loading or failed.
class AppWebView extends StatefulWidget {
  const AppWebView({required this.url, super.key});

  final String url;

  @override
  State<AppWebView> createState() => _AppWebViewState();
}

class _AppWebViewState extends State<AppWebView> {
  late final WebViewController _controller;
  bool _isLoading = true;

  void _stopLoading() {
    if (mounted && _isLoading) setState(() => _isLoading = false);
  }

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) => _stopLoading(),
          onHttpError: (_) => _stopLoading(),
          onWebResourceError: (_) => _stopLoading(),
        ),
      )
      ..loadRequest(Uri.parse(Utils.urlWithSavedLanguage(widget.url)));
  }

  @override
  Widget build(BuildContext context) {
    return _isLoading
        ? const Center(child: CircularProgressIndicator())
        : WebViewWidget(controller: _controller);
  }
}
