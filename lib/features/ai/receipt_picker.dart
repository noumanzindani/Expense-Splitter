import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

/// A receipt image ready to upload: compressed JPEG bytes plus metadata.
class ReceiptImage {
  const ReceiptImage({
    required this.bytes,
    required this.mediaType,
    required this.filename,
  });

  final List<int> bytes;
  final String mediaType;
  final String filename;
}

/// Picks a receipt photo from [source] and compresses it before upload. We cap
/// the width and re-encode as JPEG so we send a small, consistent payload (and
/// keep the user's bandwidth and our token/vision cost down).
Future<ReceiptImage?> pickAndCompressReceipt(ImageSource source) async {
  final file = await ImagePicker().pickImage(
    source: source,
    maxWidth: 2400,
    imageQuality: 90,
  );
  if (file == null) return null;

  final raw = await file.readAsBytes();
  final decoded = img.decodeImage(raw);
  if (decoded == null) {
    // Couldn't decode locally — send the original bytes as JPEG and let the
    // server sort it out.
    return ReceiptImage(bytes: raw, mediaType: 'image/jpeg', filename: 'receipt.jpg');
  }

  final resized =
      decoded.width > 1600 ? img.copyResize(decoded, width: 1600) : decoded;
  final jpg = img.encodeJpg(resized, quality: 80);

  return ReceiptImage(bytes: jpg, mediaType: 'image/jpeg', filename: 'receipt.jpg');
}
