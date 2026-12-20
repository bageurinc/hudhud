import 'package:flutter/material.dart';
import 'package:masjid_app/components/hudhud_play.dart';

/// Kecerahan tema screenshot, mengikuti `HH_THEME` (lihat flutter_test_config).
Brightness get shotBrightness =>
    HudhudPlay.dark ? Brightness.dark : Brightness.light;
