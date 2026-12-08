import 'package:flutter/material.dart';

extension $BuildContextExtension on BuildContext {
  ThemeData get theme => Theme.of(this);

  MediaQueryData get mediaQuery => MediaQuery.of(this);

  NavigatorState get navigator => Navigator.of(this);
}

extension LoadMoreScrollController on ScrollController {
  /// Calls [onLoadMore] whenever the list is scrolled to within [threshold]
  /// pixels of its end. [canLoadMore] should return `false` while a page is
  /// already loading or when there are no more pages.
  void addLoadMoreListener({
    required bool Function() canLoadMore,
    required VoidCallback onLoadMore,
    double threshold = 300,
  }) {
    addListener(() {
      if (!hasClients) return;
      if (position.pixels < position.maxScrollExtent - threshold) return;
      if (canLoadMore()) onLoadMore();
    });
  }
}
