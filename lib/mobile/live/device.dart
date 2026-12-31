import 'package:file_picker/file_picker.dart' as files;
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

import '../sample_data.dart';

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
