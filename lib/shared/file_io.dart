import 'dart:typed_data';

import 'package:accounting_app/data/exchange/entry_export.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PickedFile {
  const PickedFile(this.name, this.bytes);

  final String name;
  final Uint8List bytes;
}

/// User-directed file access only: the system picker/save dialog (Android
/// Storage Access Framework, browser download), never broad storage access.
abstract interface class FileIo {
  Future<PickedFile?> pick(List<String> extensions);

  /// Returns whether the user completed the save.
  Future<bool> save(ExportFile file);
}

/// Files above this size are refused before parsing.
const maxImportBytes = 20 * 1024 * 1024;

class PlatformFileIo implements FileIo {
  const PlatformFileIo();

  @override
  Future<PickedFile?> pick(List<String> extensions) async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: extensions,
    );
    if (file == null) return null;
    final size = await file.length();
    if (size != null && size > maxImportBytes) {
      throw const FileTooLarge();
    }
    final bytes = await file.xFile.readAsBytes();
    if (bytes.length > maxImportBytes) throw const FileTooLarge();
    return PickedFile(file.name, bytes);
  }

  @override
  Future<bool> save(ExportFile file) async {
    final uri = await FilePicker.saveFile(
      fileName: file.name,
      bytes: file.bytes,
      mimeType: file.mimeType,
    );
    return uri != null;
  }
}

class FileTooLarge implements Exception {
  const FileTooLarge();
}

final fileIoProvider = Provider<FileIo>((ref) => const PlatformFileIo());
