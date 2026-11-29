import 'dart:ui' as ui;

/// Dimensões de uma imagem em pixels.
class ImageDimensions {
  const ImageDimensions(this.width, this.height);

  final int width;
  final int height;

  double get aspectRatio => width / height;
}

/// Lê as dimensões de uma imagem sem decodificar todos os pixels.
///
/// Usa o cabeçalho do arquivo via `ImageDescriptor` do engine do Flutter,
/// que entende JPG, PNG e WebP.
class ImageProbe {
  const ImageProbe();

  Future<ImageDimensions?> dimensions(String path) async {
    ui.ImmutableBuffer? buffer;
    ui.ImageDescriptor? descriptor;
    try {
      buffer = await ui.ImmutableBuffer.fromFilePath(path);
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      if (descriptor.width <= 0 || descriptor.height <= 0) return null;
      return ImageDimensions(descriptor.width, descriptor.height);
    } catch (_) {
      return null;
    } finally {
      descriptor?.dispose();
      buffer?.dispose();
    }
  }
}
