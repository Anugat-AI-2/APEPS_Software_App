import 'dart:async';

import 'package:file_picker/file_picker.dart' as files;
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../sample_data.dart';
import '../store.dart';

/// The phone's camera and place. Throws a sentence to show when it cannot.
Future<VisitPhoto?> photoWithPlace() async {
  final shot = await ImagePicker().pickImage(
      source: ImageSource.camera, maxWidth: 1600, imageQuality: 80);
  if (shot == null) return null;
  final at = await _place();
  return VisitPhoto(
      bytes: await shot.readAsBytes(),
      latitude: at.latitude,
      longitude: at.longitude,
      accuracy: at.accuracy);
}

Future<Position> _place() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw 'Turn on Location on this phone, then take the photo again.';
  }
  var allowed = await Geolocator.checkPermission();
  if (allowed == LocationPermission.denied) {
    allowed = await Geolocator.requestPermission();
  }
  if (allowed == LocationPermission.denied ||
      allowed == LocationPermission.deniedForever) {
    throw 'The app needs your location to prove the visit. Allow it in Settings.';
  }
  try {
    return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(timeLimit: Duration(seconds: 20)));
  } on Exception {
    throw 'Your location was not found. Step outside and take the photo again.';
  }
}

Future<PdfFile?> pdfFromPhone() async {
  final found = await files.FilePicker.pickFiles(
      type: files.FileType.custom, allowedExtensions: ['pdf'], withData: true);
  final file = found?.files.firstOrNull;
  return file?.bytes == null ? null : PdfFile(file!.name, file.bytes);
}

Future<PaperFile?> listFromPhone() async {
  final found = await files.FilePicker.pickFiles(
      type: files.FileType.custom, allowedExtensions: ['xlsx', 'csv'], withData: true);
  final file = found?.files.firstOrNull;
  return file?.bytes == null ? null : PaperFile(file!.name, '', file.bytes!);
}

/// The phone asks where to keep it.
Future<bool> keepOnPhone(String name, Uint8List bytes) async {
  final at = await files.FilePicker.saveFile(fileName: name, bytes: bytes);
  // A browser says nothing and puts it with the downloads.
  return kIsWeb || at != null;
}

Future<PaperFile?> paperFromPhone(String from) async {
  if (from == 'pdf') {
    final pdf = await pdfFromPhone();
    return pdf == null ? null : PaperFile(pdf.name, 'application/pdf', pdf.bytes!);
  }
  final shot = await ImagePicker().pickImage(
      source: from == 'camera' ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 2000, imageQuality: 85);
  if (shot == null) return null;
  final png = shot.name.toLowerCase().endsWith('.png');
  return PaperFile(shot.name, png ? 'image/png' : 'image/jpeg', await shot.readAsBytes());
}

/// Shows Android's own question, or the settings when it was refused for good.
Future<bool> allowOnPhone(String what) async {
  // A browser asks by itself when the camera or place is first used.
  if (kIsWeb) return true;
  final ask = switch (what) {
    'Notifications' => Permission.notification,
    'Location' => Permission.locationWhenInUse,
    _ => Permission.camera,
  };
  final answer = await ask.request();
  if (answer.isPermanentlyDenied) await openAppSettings();
  return answer.isGranted || answer.isLimited;
}

/// Reads answers aloud with the phone's own voice.
class PhoneVoice {
  late final _tts = FlutterTts();
  int _turn = 0;

  /// The phone takes only so much at a time, so long answers go in parts.
  static List<String> parts(String text, [int most = 3000]) {
    final all = <String>[];
    var left = text.trim();
    while (left.length > most) {
      var cut = left.lastIndexOf(RegExp(r'[.!?\n।]'), most - 1) + 1;
      if (cut == 0) cut = left.lastIndexOf(' ', most - 1) + 1;
      if (cut == 0) cut = most;
      all.add(left.substring(0, cut).trim());
      left = left.substring(cut).trim();
    }
    return [...all, if (left.isNotEmpty) left];
  }

  Future<bool> read(String text) async {
    final mine = ++_turn;
    try {
      await _tts.stop();
      await _tts.awaitSpeakCompletion(true);
      final hindi = RegExp('[\u0900-\u097F]').hasMatch(text);
      await _tts.setLanguage(hindi ? 'hi-IN' : 'en-IN');
      for (final part in parts(text)) {
        if (mine != _turn) return true;
        if (!await _say(part)) return false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// A phone without a voice never answers, so silence counts as a no.
  Future<bool> _say(String part) async {
    final over = Completer<bool>();
    void end(bool well) {
      if (!over.isCompleted) over.complete(well);
    }

    final silent = Timer(const Duration(seconds: 8), () => end(false));
    _tts
      ..setStartHandler(silent.cancel)
      ..setCancelHandler(() => end(true))
      ..setErrorHandler((_) => end(false));
    unawaited(_tts.speak(part).then((said) => end(said != 0), onError: (_) => end(false)));
    final well = await over.future;
    silent.cancel();
    return well;
  }

  Future<void> stop() async {
    _turn++;
    try {
      await _tts.stop();
    } catch (_) {
      // Nothing was being read.
    }
  }
}

/// Writes down what is said until the person stops speaking.
Future<String?> listenOnPhone(ValueChanged<String> soFar) async {
  final ear = SpeechToText(), done = Completer<String?>();
  var heard = '';
  void end([_]) {
    if (!done.isCompleted) done.complete(heard.isEmpty ? null : heard);
  }

  try {
    final can = await ear.initialize(
        onError: end, onStatus: (s) => s == 'done' ? end() : null);
    if (!can) return null;
    await ear.listen(
        onResult: (r) {
          soFar(heard = r.recognizedWords);
          if (r.finalResult) end();
        },
        listenFor: const Duration(seconds: 40),
        pauseFor: const Duration(seconds: 4));
    return await done.future
        .timeout(const Duration(seconds: 45), onTimeout: () => heard.isEmpty ? null : heard);
  } catch (_) {
    return null;
  }
}

Future<SitePlace> placeNow() async {
  try {
    final at = await _place();
    return SitePlace('Where you are now', at.latitude, at.longitude);
  } on String catch (why) {
    throw ApiProblem(why.replaceFirst('take the photo again', 'try again'));
  }
}
