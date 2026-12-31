import 'package:flutter/material.dart';

import 'mobile/app.dart';
import 'mobile/live/live_model.dart';

/// Start file for the design samples only:
///
///     flutter run -t lib/main_samples.dart
///
/// With `--dart-define=APEPS_SERVER=...` the same pages read from and write to
/// that server. See `LiveModel.fromBuild` for how people sign in to it. Without it the data is made up and nothing is sent.
///
/// The staff app still starts from `lib/main.dart` and is not affected.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(MobileSampleApp(model: await LiveModel.fromBuild()));
}
