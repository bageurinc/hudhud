import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart' show Toast, ToastGravity;

final hudhudMessengerKey = GlobalKey<ScaffoldMessengerState>();

class HudhudSnackBar extends SnackBar {
  HudhudSnackBar({
    super.key,
    required Widget content,
    super.action,
    super.duration = const Duration(seconds: 3),
  }) : super(
          content: _ToastContent(child: content),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFFBF5439),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Colors.white, width: 1.5),
          ),
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          actionOverflowThreshold: 0.5,
          elevation: 4,
        );
}

class _ToastContent extends StatelessWidget {
  const _ToastContent({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.info_outline, color: Colors.white, size: 16),
          const SizedBox(width: 8),
          Expanded(
              child: DefaultTextStyle.merge(
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w700),
            child: child,
          )),
        ],
      );
}

class HudhudToast {
  static void showToast(
      {required String msg,
      Toast? toastLength,
      ToastGravity? gravity,
      Color? backgroundColor,
      Color? textColor,
      int? timeInSecForIosWeb,
      double? fontSize}) {
    final messenger = hudhudMessengerKey.currentState;
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(HudhudSnackBar(
        content: Text(msg),
        duration: Duration(seconds: toastLength == Toast.LENGTH_LONG ? 4 : 2),
      ));
  }
}
