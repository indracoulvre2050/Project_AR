import 'package:flutter/material.dart';

class FurnitureItem {
  final String id;
  final String name;
  final String category;
  final String modelPath;
  final String webUrl; 
  final IconData icon;
  final double width; 
  final double height;
  final double depth;
  final double defaultScale;
  final Color color;

  const FurnitureItem({
    required this.id,
    required this.name,
    required this.category,
    required this.modelPath,
    required this.webUrl,
    required this.icon,
    required this.width,
    required this.height,
    required this.depth,
    this.defaultScale = 1.0,
    this.color = const Color(0xFF8B5A3C),
  });
}

class FurnitureCatalog {
  static const List<FurnitureItem> items = [
    FurnitureItem(
      id: 'meja_01',
      name: 'Meja',
      category: 'Ruang Kerja',
      modelPath: 'assets/models/meja.glb',
      webUrl: 'https://github.com/indracoulvre2050/Assets-3D/raw/refs/heads/main/meja.glb',
      icon: Icons.table_bar,
      width: 1.2,
      height: 0.75,
      depth: 0.6,
      defaultScale: 0.3,
      color: const Color(0xFF8B5A3C),
    ),
    FurnitureItem(
      id: 'laci_01',
      name: 'Laci',
      category: 'Penyimpanan',
      modelPath: 'assets/models/laci.glb',
      webUrl: 'https://github.com/indracoulvre2050/Assets-3D/raw/refs/heads/main/laci.glb',
      icon: Icons.inventory_2,
      width: 0.6,
      height: 0.8,
      depth: 0.4,
      defaultScale: 0.3,
      color: const Color(0xFF6B4423),
    ),
    FurnitureItem(
      id: 'lampu_01',
      name: 'Lampu',
      category: 'Dekorasi',
      modelPath: 'assets/models/lampu.glb',
      webUrl: 'https://github.com/indracoulvre2050/Assets-3D/raw/refs/heads/main/lampu.glb',
      icon: Icons.lightbulb_outline,
      width: 0.3,
      height: 1.5,
      depth: 0.3,
      defaultScale: 0.3,
      color: const Color(0xFFD4AF37),
    ),
    FurnitureItem(
      id: 'kipas_01',
      name: 'Kipas Angin',
      category: 'Elektronik',
      modelPath: 'assets/models/kipas.glb',
      webUrl: 'https://github.com/indracoulvre2050/Assets-3D/raw/refs/heads/main/kipas.glb',
      icon: Icons.air,
      width: 0.5,
      height: 1.2,
      depth: 0.5,
      defaultScale: 0.3,
      color: const Color(0xFFB0B0B0),
    ),
    FurnitureItem(
      id: 'wastafel_01',
      name: 'Wastafel',
      category: 'Kamar Mandi',
      modelPath: 'assets/models/wastafel.glb',
      webUrl: 'https://github.com/indracoulvre2050/Assets-3D/raw/refs/heads/main/wastafel.glb',
      icon: Icons.water_drop,
      width: 0.6,
      height: 0.85,
      depth: 0.45,
      defaultScale: 0.3,
      color: const Color(0xFFE8E8E8),
    ),
    FurnitureItem(
      id: 'pohon_01',
      name: 'Tanaman Hias',
      category: 'Dekorasi',
      modelPath: 'assets/models/pohon.glb',
      webUrl: 'https://github.com/indracoulvre2050/Assets-3D/raw/refs/heads/main/pohon.glb',
      icon: Icons.park,
      width: 0.4,
      height: 1.0,
      depth: 0.4,
      defaultScale: 0.3,
      color: const Color(0xFF2E7D32),
    ),
  ];

  static List<String> get categories => 
      items.map((e) => e.category).toSet().toList();

  static List<FurnitureItem> getByCategory(String category) =>
      items.where((e) => e.category == category).toList();
}