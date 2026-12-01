import "package:flutter/material.dart";
import 'dart:io';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:ar_flutter_plugin/ar_flutter_plugin.dart';
import 'package:ar_flutter_plugin/datatypes/config_planedetection.dart';
import 'package:ar_flutter_plugin/datatypes/node_types.dart';
import 'package:ar_flutter_plugin/managers/ar_anchor_manager.dart';
import 'package:ar_flutter_plugin/managers/ar_location_manager.dart';
import 'package:ar_flutter_plugin/managers/ar_object_manager.dart';
import 'package:ar_flutter_plugin/managers/ar_session_manager.dart';
import 'package:ar_flutter_plugin/models/ar_node.dart';
import 'package:vector_math/vector_math_64.dart' hide Colors;
import 'package:permission_handler/permission_handler.dart';
import 'package:project/models/furniture_item.dart';

class ARScreen extends StatefulWidget {
  const ARScreen({super.key});

  @override
  State<ARScreen> createState() => _ARScreenState();
}

class _ARScreenState extends State<ARScreen> {
  ARSessionManager? arSessionManager;
  ARObjectManager? arObjectManager;

  final List<ARNode> _placedNodes = [];
  ARNode? _selectedNode;
  FurnitureItem? _selectedFurniture;
  bool _isLoading = false;
  bool _is3DVisible = true;
  String _statusMessage = 'Meminta izin kamera';

  @override
  void initState() {
    super.initState();
    _requestCameraPermission();
  }
  List<Map<String, dynamic>> _hiddenFurnitureData = [];

  Future<void> _requestCameraPermission() async {
    final status = await Permission.camera.request();
    print("Status Izin Kamera: $status");
    if (status.isGranted) {
      setState(() => _statusMessage = 'Arahkan kamera ke lantai dan pilih furniture di bawah untuk ditempatkan');
    } else {
      setState(() => _statusMessage = 'Izin kamera ditolak, aplikasi tidak dapat berjalan tanpa izin kamera');
    }
  }

  @override
  void dispose() {
    arSessionManager?.dispose();
    super.dispose();
  }

  void onARViewCreated(
    ARSessionManager sessionManager,
    ARObjectManager objectManager,
    ARAnchorManager anchorManager,
    ARLocationManager locationManager,
  ) {
    arSessionManager = sessionManager;
    arObjectManager = objectManager;
    
    setState(() {
      _statusMessage = 'Gerakkan kamera ke kiri dan kanan untuk mendeteksi lantai';
    });

    arSessionManager!.onInitialize(
      showFeaturePoints: false,
      showPlanes: true,
      showWorldOrigin: false,
      handleTaps: true,
    );
    arObjectManager!.onInitialize();

    arSessionManager!.onPlaneOrPointTap = _onPlaneTapped;
    arObjectManager!.onNodeTap = _onNodeTapped;
  }
  
  Future<String> _getLocalPath(String assetPath) async {
    final byteData = await rootBundle.load(assetPath);
    final fileName = assetPath.split('/').last;
    final tempDir = await getTemporaryDirectory();
    final file = File('${tempDir.path}/$fileName');
    
    await file.writeAsBytes(
      byteData.buffer.asUint8List(byteData.offsetInBytes, byteData.lengthInBytes),
    );
    
    return file.path; 
  }

  Future<void> _onPlaneTapped(List<dynamic> hitTestResults) async {
    if (_selectedFurniture == null) {
      setState(() {
        _statusMessage = 'Pilih furniture di bawah terlebih dahulu';
      });
      return;
    }
    if (hitTestResults.isEmpty) return;

    setState(() {
      _isLoading = true;
      _statusMessage = '${_selectedFurniture!.name} sedang ditempatkan';
    });

    try {
      Vector3 tapPosition = Vector3(0, 0, -1.0); 
      
      if (hitTestResults.first is Map) {
        final posMap = hitTestResults.first['position'];
        tapPosition = Vector3(
          (posMap['x'] as num).toDouble(),
          (posMap['y'] as num).toDouble(),
          (posMap['z'] as num).toDouble(),
        );
      }

      final newNode = ARNode(
        type: NodeType.webGLB, 
        uri: _selectedFurniture!.webUrl,
        name: "furniture_${DateTime.now().millisecondsSinceEpoch}",
        scale: Vector3.all(_selectedFurniture!.defaultScale),
        position: tapPosition,
      );

      // final newNode = ARNode(
      //   type: NodeType.localGLTF2,
      //   uri: _selectedFurniture!.modelPath,
      //   name: "furniture_${DateTime.now().millisecondsSinceEpoch}", 
      //   scale: Vector3.all(1.0),
      //   position: tapPosition,
      // );

      final added = await arObjectManager!.addNode(newNode);

      if (added == true && mounted) {
        setState(() {
          _placedNodes.add(newNode);
          _selectedNode = newNode;
          _isLoading = false;
          _statusMessage = 'Berhasil menempatkan ${_selectedFurniture!.name}';
        });
      } else if (mounted) {
        setState(() {
          _isLoading = false;
          _statusMessage = 'Gagal menempatkan furniture';
        });
        _showSnackBar('Gagal memuat model', Colors.red);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _statusMessage = 'Error: $e';
        });
        _showSnackBar('Error: $e', Colors.red);
      }
    }
  }

  void _onNodeTapped(List<String> nodeNames) {
    if (nodeNames.isEmpty) return;
    final tappedNode = _placedNodes.firstWhere(
      (node) => node.name == nodeNames.first,
      orElse: () => _placedNodes.first,
    );
    setState(() {
      _selectedNode = tappedNode;
      _statusMessage = 'Furniture terpilih, Gunakan kontrol di bawah untuk memindahkan/memutar';
    });
  }

  Future<void> _moveNode(Vector3 offset) async {
    if (_selectedNode == null) {
      _showSnackBar('Pilih furniture terlebih dahulu untuk memindahkan', Colors.orange);
      return;
    }
    try {
      final currentPosition = _selectedNode!.position.clone();
      final newPosition = currentPosition + offset;

      await arObjectManager!.removeNode(_selectedNode!);
      _selectedNode!.position = newPosition;
      
      final success = await arObjectManager!.addNode(_selectedNode!);
      
      if (success == true) {
        _showSnackBar('Furniture dipindahkan', Colors.blue);
      } else {
        _showSnackBar('Gagal memindahkan furniture', Colors.red);
      }
    } catch (e) {
      _showSnackBar('Error saat memindahkan: $e', Colors.red);
    }
  }

  Future<void> _rotateNode(double angleDegrees) async {
    if (_selectedNode == null) {
      _showSnackBar('Pilih furniture terlebih dahulu untuk mengubah', Colors.orange);
      return;
    }

    try {
      final currentRotation = _selectedNode!.rotation.clone();
      final radians = angleDegrees * 3.14159 / 180;

      final rotationMatrix = Matrix3.rotationY(radians);
      final newRotation = currentRotation * rotationMatrix;

      await arObjectManager!.removeNode(_selectedNode!);
      _selectedNode!.rotation = newRotation;
      final success = await arObjectManager!.addNode(_selectedNode!);

      if (success == true) {
        _showSnackBar('Furniture diputar ${angleDegrees}°', Colors.blue);
      }
    } catch (e) {
      _showSnackBar('Error saat memutar: $e', Colors.red);
    }
  }

  Future<void> _scaleNode(double scaleFactor) async {
    if (_selectedNode == null) {
      _showSnackBar('Pilih furniture terlebih dahulu untuk mengubah skala', Colors.orange);
      return;
    }

    try {
      final currentScale = _selectedNode!.scale.clone();
      final newScale = currentScale * scaleFactor;

      final clampedScale = Vector3(
        newScale.x.clamp(0.1, 3.0),
        newScale.y.clamp(0.1, 3.0),
        newScale.z.clamp(0.1, 3.0),
      );

      await arObjectManager!.removeNode(_selectedNode!);
      _selectedNode!.scale = clampedScale;
      final success = await arObjectManager!.addNode(_selectedNode!);

      if (success == true) {
        final scalePercent = (clampedScale.x * 100).round();
        _showSnackBar('Skala: $scalePercent%', Colors.blue);
      }
    } catch (e) {
      _showSnackBar('Error saat mengubah skala: $e', Colors.red);
    }
  }
  
  Future<void> _resetNode() async {
    if (_selectedNode == null) return;

    try {
      await arObjectManager!.removeNode(_selectedNode!);
      _selectedNode!.position = Vector3(0, 0, -1.0);
      _selectedNode!.rotation = Matrix3.identity();
      _selectedNode!.scale = Vector3.all(1.0);
      await arObjectManager!.addNode(_selectedNode!);
      
      _showSnackBar('Furniture direset ke posisi awal', Colors.green);
    } catch (e) {
      _showSnackBar('Error saat reset: $e', Colors.red);
    }
  }

  Future<void> _deleteSelectedNode() async {
    if (_selectedNode == null) return;
    await arObjectManager!.removeNode(_selectedNode!);
    setState(() {
      _placedNodes.remove(_selectedNode);
      _selectedNode = null;
      _statusMessage = 'Furniture dihapus';
    });
  }

    Future<void> _toggle3DVisibility() async {
    if (arObjectManager == null) return;

    setState(() {
      _is3DVisible = !_is3DVisible;
    });

    if (_is3DVisible) {
      _showSnackBar('Menampilkan kembali furniture...', Colors.blue);
      
      for (var data in _hiddenFurnitureData) {
        final newNode = ARNode(
          type: data['type'],
          uri: data['uri'],
          name: "restored_${DateTime.now().millisecondsSinceEpoch}_${data['id']}", 
          scale: data['scale'],
          position: data['position'],
          rotation: data['rotation'],
        );

        final success = await arObjectManager!.addNode(newNode);
        if (success == true) {
          _placedNodes.add(newNode);
        }
      }
      _hiddenFurnitureData.clear(); 
      
    } else {
      _showSnackBar('Menyembunyikan furniture (Mode Bandingkan)', Colors.orange);
      
      for (var node in _placedNodes) {
        _hiddenFurnitureData.add({
          'id': node.name,
          'type': node.type,
          'uri': node.uri,
          'position': node.position.clone(),
          'rotation': node.rotation.clone(),
          'scale': node.scale.clone(),
        });
        
        await arObjectManager!.removeNode(node);
      }
      _placedNodes.clear(); 
    }
  }

  void _showSnackBar(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: color, duration: const Duration(seconds: 0, milliseconds: 600)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          ARView(
            onARViewCreated: onARViewCreated,
            planeDetectionConfig: PlaneDetectionConfig.horizontalAndVertical,
          ),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                children: [
                  _buildCircleButton(icon: Icons.arrow_back, onTap: () => Navigator.pop(context)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(color: Colors.black.withOpacity(0.6), borderRadius: BorderRadius.circular(20)),
                      child: Row(
                        children: [
                          if (_isLoading) const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          else Icon(_is3DVisible ? Icons.check_circle : Icons.visibility_off, color: _is3DVisible ? Colors.greenAccent : Colors.orange, size: 18),
                          const SizedBox(width: 8),
                          Expanded(child: Text(_statusMessage, style: const TextStyle(color: Colors.white, fontSize: 12), overflow: TextOverflow.ellipsis)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  _buildCircleButton(icon: _is3DVisible ? Icons.visibility : Icons.visibility_off, onTap: _toggle3DVisibility),
                ],
              ),
            ),
          ),

          if (_selectedNode != null)
            Positioned(
              bottom: 130,
              left: 16, right: 16,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.black.withOpacity(0.75), borderRadius: BorderRadius.circular(20)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildIconButton(icon: Icons.rotate_left, onTap: () => _rotateNode(-15)),
                    _buildIconButton(icon: Icons.zoom_out, onTap: () => _scaleNode(0.9)),
                    _buildIconButton(icon: Icons.refresh, onTap: _resetNode),
                    // _buildIconButton(icon: Icons.center_focus_strong, onTap: () { /* Bisa tambah reset */ }),
                    _buildIconButton(icon: Icons.zoom_in, onTap: () => _scaleNode(1.1)),
                    _buildIconButton(icon: Icons.rotate_right, onTap: () => _rotateNode(15)),
                    _buildIconButton(icon: Icons.delete_outline, onTap: _deleteSelectedNode, isDanger: true),
                  ],
                ),
              ),
            ),

          Positioned(
            bottom: 0, left: 0, right: 0,
            child: SafeArea(
              child: Container(
                height: 110,
                decoration: BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black.withOpacity(0.8)]),
                ),
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  itemCount: FurnitureCatalog.items.length,
                  itemBuilder: (context, index) {
                    final item = FurnitureCatalog.items[index];
                    final isSelected = _selectedFurniture?.id == item.id;
                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          if (_selectedFurniture?.id == item.id) {
                            _selectedFurniture = null;
                            _statusMessage = 'Pilihan furniture dibatalkan, silakan pilih furniture lain';
                            _showSnackBar('Pilihan furniture dibatalkan', Colors.red);
                          } 
                          else {
                            _selectedFurniture = item;
                            _statusMessage = '${item.name} dipilih, arahkan kamera ke lantai untuk menempatkan';
                            _showSnackBar('${item.name} dipilih, Tap lantai untuk menempatkan', Colors.green);
                          }
                        });
                      },
                      child: Container(
                        width: 85,
                        margin: const EdgeInsets.only(right: 12),
                        decoration: BoxDecoration(
                          color: isSelected ? const Color(0xFF175C25) : Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: isSelected ? Colors.white : Colors.transparent, width: 2),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(item.icon, color: Colors.white, size: 32),
                            const SizedBox(height: 6),
                            Text(item.name, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold), textAlign: TextAlign.center, maxLines: 2),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCircleButton({required IconData icon, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(width: 44, height: 44, decoration: BoxDecoration(color: Colors.black.withOpacity(0.6), shape: BoxShape.circle, border: Border.all(color: Colors.white.withOpacity(0.3))), child: Icon(icon, color: Colors.white, size: 20)),
    );
  }

  Widget _buildIconButton({required IconData icon, required VoidCallback onTap, bool isDanger = false}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44, height: 44,
        decoration: BoxDecoration(color: isDanger ? Colors.red.withOpacity(0.3) : Colors.white.withOpacity(0.15), shape: BoxShape.circle),
        child: Icon(icon, color: isDanger ? Colors.redAccent : Colors.white, size: 22),
      ),
    );
  }
}