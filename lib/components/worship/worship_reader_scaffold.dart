import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:masjid_app/components/sub_header.dart';
import 'package:masjid_app/components/hudhud_play.dart';

class WorshipReaderScaffold extends StatelessWidget {
  const WorshipReaderScaffold({
    super.key,
    required this.title,
    this.subtitle,
    this.actions,
    required this.body,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.padding,
  });

  final String title;
  final String? subtitle;
  final List<Widget>? actions;
  final Widget body;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: HudhudPlay.background,
        body: SafeArea(
          child: Column(
            children: [
              HudhudSubHeader(
                  title: title, subtitle: subtitle, actions: actions ?? const []),
              Expanded(
                child: padding != null
                    ? Padding(padding: padding!, child: body)
                    : body,
              ),
            ],
          ),
        ),
        bottomNavigationBar: bottomNavigationBar,
        floatingActionButton: floatingActionButton,
      ),
    );
  }
}
