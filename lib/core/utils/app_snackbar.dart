import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Helper terpusat agar seluruh SnackBar Memorix selalu tampil di bagian atas layar.
class AppSnackBar {
  const AppSnackBar._();

  static void show(BuildContext context, String message) {
    final messenger = ScaffoldMessenger.of(context);
    final media = MediaQuery.of(context);
    final bottomMargin = math.max(
      16.0,
      media.size.height - media.padding.top - kToolbarHeight - 110,
    );

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          margin: EdgeInsets.fromLTRB(16, 12, 16, bottomMargin),
          dismissDirection: DismissDirection.up,
        ),
      );
  }
}
