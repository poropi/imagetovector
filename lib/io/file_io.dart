import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_selector/file_selector.dart';

Future<Uint8List?> pickImageBytes() async {
  const typeGroup = XTypeGroup(
    label: 'images',
    extensions: ['png', 'jpg', 'jpeg', 'bmp', 'gif', 'webp'],
  );
  final file = await openFile(acceptedTypeGroups: [typeGroup]);
  if (file == null) return null;
  return file.readAsBytes();
}

Future<bool> saveSvg(String svg, {String suggestedName = 'output.svg'}) async {
  final location = await getSaveLocation(
    suggestedName: suggestedName,
    acceptedTypeGroups: const [
      XTypeGroup(label: 'SVG', extensions: ['svg']),
    ],
  );
  if (location == null) return false;
  await File(location.path).writeAsString(svg, encoding: utf8);
  return true;
}
