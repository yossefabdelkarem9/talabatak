import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseFirestore;
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

import '../core/env.dart';
import '../core/errors.dart';
import '../core/local_server.dart';
import '../core/logger.dart';
import 'backend.dart';

/// Picks a photo, shrinks it on the phone and uploads it.
class ImageRepository {
  ImageRepository(this._storage, this._db);

  final FirebaseStorage _storage;
  final FirebaseFirestore _db;
  final _picker = ImagePicker();

  static const _maxBytes = 3 * 1024 * 1024; // same limit as storage.rules

  /// Returns null when the person closes the picker.
  Future<XFile?> pick({bool camera = false}) => guard(() async {
        final file = await _picker.pickImage(
          source: camera ? ImageSource.camera : ImageSource.gallery,
          maxWidth: 1080,
          maxHeight: 1080,
          imageQuality: 80,
        );
        if (file != null && await file.length() > _maxBytes) {
          throw const AppException('الصورة كبيرة جدًا. الحد الأقصى 3 ميجابايت.');
        }
        return file;
      });

  Future<String> uploadProfile(String uid, XFile file) => _upload('profile_pictures/$uid', file);
  Future<String> uploadStore(String storeId, XFile file) => _upload('merchants/$storeId', file);

  /// A new name every time, so phones never show an old cached picture.
  Future<String> _upload(String folder, XFile file) => guard(() async {
        final ref = _storage.ref('$folder/${newId(_db)}');
        final type = file.mimeType ?? (file.name.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg');
        await ref.putData(
          await file.readAsBytes(),
          SettableMetadata(contentType: type, cacheControl: 'public, max-age=31536000'),
        );
        return ref.getDownloadURL();
      });

  /// Best effort: a picture that is no longer used costs storage, nothing else.
  Future<void> deleteUrl(String url) async {
    if (url.isEmpty) return;
    try {
      await _storage.refFromURL(url).delete();
    } catch (e) {
      Log.info('Old picture not deleted: $e');
    }
  }
}

/// Pictures uploaded locally carry the server address they were uploaded
/// from. This points them at the address used now.
String imageUrl(String url) {
  if (!AppEnv.isLocal) return url;
  final uri = Uri.tryParse(url);
  return uri != null && uri.port == LocalServer.storagePort
      ? uri.replace(host: LocalServer.host).toString()
      : url;
}
