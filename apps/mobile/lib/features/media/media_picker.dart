import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';

/// Seçilen görüntü: düz baytlar + MIME. Baytlar yalnız BELLEKTE tutulur;
/// şifreleme öncesi EXIF strip [sealMedia] içinde zorunludur (H10).
class PickedImage {
  final Uint8List bytes;
  final String mimeType; // image/jpeg | image/png
  const PickedImage(this.bytes, this.mimeType);
}

/// Galeri görüntü seçici soyutlaması (test'te fake; plugin bağımlılığı izole).
abstract class MediaPicker {
  /// Kullanıcı seçim yapmazsa null. Yalnız JPEG/PNG döner (diğerleri null —
  /// sealMedia zaten desteklemez; sessiz geçiş yerine seçim reddi).
  Future<PickedImage?> pickImage();
}

/// Gerçek `image_picker` implementasyonu. `requestFullMetadata: false` →
/// iOS'ta konum/EXIF metadata'sına hiç erişilmez (defense-in-depth; strip yine zorunlu).
class GalleryMediaPicker implements MediaPicker {
  final ImagePicker _picker = ImagePicker();

  @override
  Future<PickedImage?> pickImage() async {
    final x = await _picker.pickImage(
      source: ImageSource.gallery,
      requestFullMetadata: false,
      // Büyük fotoğrafları makul boyuta indir (re-encode → çoğu metadata da düşer).
      maxWidth: 2048,
      maxHeight: 2048,
      imageQuality: 88,
    );
    if (x == null) return null;
    final bytes = await x.readAsBytes();
    final mime = _detectMime(bytes, x.mimeType, x.name);
    if (mime == null) return null; // desteklenmeyen tip → reddet (fail-closed)
    return PickedImage(bytes, mime);
  }

  /// MIME tespiti: önce magic bytes (güvenilir), sonra plugin/mime, sonra uzantı.
  static String? _detectMime(Uint8List b, String? reported, String name) {
    if (b.length > 2 && b[0] == 0xff && b[1] == 0xd8) return 'image/jpeg';
    if (b.length > 8 &&
        b[0] == 137 &&
        b[1] == 80 &&
        b[2] == 78 &&
        b[3] == 71) {
      return 'image/png';
    }
    if (reported == 'image/jpeg' || reported == 'image/png') return reported;
    final n = name.toLowerCase();
    if (n.endsWith('.jpg') || n.endsWith('.jpeg')) return 'image/jpeg';
    if (n.endsWith('.png')) return 'image/png';
    return null;
  }
}
