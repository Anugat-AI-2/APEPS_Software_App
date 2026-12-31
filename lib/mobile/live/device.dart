import 'dart:async';

import 'package:file_picker/file_picker.dart' as files;
import 'package:flutter/foundation.dart';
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
