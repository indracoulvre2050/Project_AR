class ARService {
  static bool isValidModelPath(String path) {
    return path.endsWith('.glb') || path.endsWith('.gltf');
  }
  static String formatDimensions(double w, double h, double d) {
    return '${w.toStringAsFixed(2)} × ${h.toStringAsFixed(2)} × ${d.toStringAsFixed(2)} m';
  }
}