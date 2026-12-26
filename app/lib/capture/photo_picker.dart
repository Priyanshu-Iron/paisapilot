import 'dart:io';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

import 'shared_intake.dart';

/// Lets the person choose screenshots in the phone's own picker, which needs no permission on
/// Android or iOS.
Future<List<RawFile>> pickPhotos() async {
  if (ImagePickerPlatform.instance case final ImagePickerAndroid android) {
    android.useAndroidPhotoPicker = true;
  }
  final picked = await ImagePicker().pickMultiImage(limit: 10, requestFullMetadata: false);
  return [
    for (final photo in picked)
      (bytes: await _readOnce(photo), name: photo.name, modifiedAt: null, tooBig: false),
  ];
}

/// The picker leaves a copy in the app's cache. Reading it is all that copy is for.
Future<Uint8List?> _readOnce(XFile photo) async {
  final copy = File(photo.path);
  try {
    return await photo.readAsBytes();
  } on FileSystemException {
    return null;
  } finally {
    if (await copy.exists()) await copy.delete();
  }
}
