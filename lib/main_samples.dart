import 'package:flutter/material.dart';

import 'mobile/app.dart';
import 'mobile/live/live_model.dart';

/// Start file for the design samples only:
///
///     flutter run -t lib/main_samples.dart
///
/// With `--dart-define=APEPS_SERVER=...` the same pages read from and write to
/// that server. Without it the data is made up and nothing is sent.
///
/// The staff app still starts from `lib/main.dart` and is not affected.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final live = LiveModel.fromBuild();
  runApp(MobileSampleApp(model: live, skipIntro: live != null));
}
