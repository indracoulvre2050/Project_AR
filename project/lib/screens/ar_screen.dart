import "package:flutter/material.dart";
// import 'dart:io';
// import 'package:flutter/services.dart' show rootBundle;
// import 'package:path_provider/path_provider.dart';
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

List<Map<String, dynamic>> _hiddenFurnitureData = [];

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
  
  // Future<String> _getLocalPath(String assetPath) async {
  //   final byteData = await rootBundle.load(assetPath);
  //   final fileName = assetPath.split('/').last;
  //   final tempDir = await getTemporaryDirectory();
  //   final file = File('${tempDir.path}/$fileName');
    
  //   if (!await file.exists()) {
  //     final byteData = await rootBundle.load(assetPath);
  //     await file.writeAsBytes(
  //       byteData.buffer.asUint8List(byteData.offsetInBytes, byteData.lengthInBytes),
  //     );
  //   };
    
  //   return file.path; 
  // }

  Future<void> _onPlaneTapped(List<dynamic> hitTestResults) async {
    if (_selectedFurniture == null || !_is3DVisible) {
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
      Vector3 tapPosition = Vector3(0, -3, -1.0); 
      
      try {
        final firstHit = hitTestResults.first;
        if (firstHit is Map) {
          final pos = firstHit['position'];
          if (pos is Map) {
            tapPosition = Vector3(
              (pos['x'] as num).toDouble(),
              (pos['y'] as num).toDouble(),
              (pos['z'] as num).toDouble(),
            );
          }
        }
      } catch (e) {
        print("Gagal memuat posisi titik, menggunakan posisi default: $e");
      }

      tapPosition.y -= 0.3;
      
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
      await arObjectManager!.removeNode(_selectedNode!);
      
      final movedNode = ARNode(
        type: _selectedNode!.type,
        uri: _selectedNode!.uri,
        name: "moved_${DateTime.now().millisecondsSinceEpoch}",
        scale: _selectedNode!.scale,
        position: _selectedNode!.position + offset, 
      );
      final success = await arObjectManager!.addNode(movedNode);
      
      if (success == true) {
        _placedNodes.remove(_selectedNode);
        _placedNodes.add(movedNode);
        _selectedNode = movedNode; 
      }
    } catch (e) {
      _showSnackBar('Gagal menggeser: $e', Colors.red);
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
      final newRotation = rotationMatrix * currentRotation;

      await arObjectManager!.removeNode(_selectedNode!);
      _selectedNode!.rotation = newRotation;
      final success = await arObjectManager!.addNode(_selectedNode!);

      if (success == true) {}
    } catch (e) {
      _showSnackBar('Error saat memutar: $e', Colors.red);
    }
  }
  
  Future<void> _resetNode() async {
    if (_selectedNode == null) return;

    try {
      await arObjectManager!.removeNode(_selectedNode!);
      _selectedNode!.position = Vector3(0, -3, -1.0);
      _selectedNode!.rotation = Matrix3.identity();
      _selectedNode!.scale = Vector3.all(_selectedFurniture!.defaultScale);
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
      _showSnackBar('Menampilkan kembali furniture', Colors.blue);
      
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
      _showSnackBar('Menyembunyikan furniture', Colors.orange);
      
      for (var node in _placedNodes) {
        _hiddenFurnitureData.add({
          'id': node.name,
          'type': node.type,
          'uri': node.uri,
          'position': node.position.clone(),
          'rotation': null,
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
                  
                  GestureDetector(
                    onTap: _toggle3DVisibility,
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: _is3DVisible ? const Color(0xFF175C25) : Colors.grey.shade700,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white.withOpacity(0.3)),
                      ),
                      child: Icon(
                        _is3DVisible ? Icons.visibility : Icons.visibility_off,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (_selectedNode != null)
            Positioned(
              bottom: 130,
              right: 12,
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.75),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white.withOpacity(0.2)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildDpadButton(
                          icon: Icons.rotate_left,
                          onTap: () => _rotateNode(-30),
                          label: 'Putar Kiri',
                        ),
                        const SizedBox(width: 8),
                        _buildDpadButton(
                          icon: Icons.arrow_upward,
                          onTap: () => _moveNode(Vector3(0, 0, -0.2)),
                          label: 'Maju',
                          isPrimary: true,
                        ),
                        const SizedBox(width: 8),
                        _buildDpadButton(
                          icon: Icons.rotate_right,
                          onTap: () => _rotateNode(30),
                          label: 'Putar Kanan',
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildDpadButton(
                          icon: Icons.arrow_back,
                          onTap: () => _moveNode(Vector3(-0.2, 0, 0)),
                          label: 'Geser Kiri',
                          isPrimary: true,
                        ),
                        const SizedBox(width: 8),
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: const Color(0xFF175C25),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF175C25).withOpacity(0.5),
                                blurRadius: 6,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                          child: const Icon(Icons.center_focus_strong, color: Colors.white, size: 20),
                        ),
                        const SizedBox(width: 8),
                        _buildDpadButton(
                          icon: Icons.arrow_forward,
                          onTap: () => _moveNode(Vector3(0.2, 0, 0)),
                          label: 'Geser Kanan',
                          isPrimary: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildDpadButton(
                          icon: Icons.refresh,
                          onTap: _resetNode,
                          label: 'Reset',
                        ),
                        const SizedBox(width: 8),
                        _buildDpadButton(
                          icon: Icons.arrow_downward,
                          onTap: () => _moveNode(Vector3(0, 0, 0.2)),
                          label: 'Mundur',
                          isPrimary: true,
                        ),
                        const SizedBox(width: 8),
                        _buildDpadButton(
                          icon: Icons.delete_outline,
                          onTap: _deleteSelectedNode,
                          label: 'Hapus',
                          isDanger: true,
                        ),
                      ],
                    ),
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

  Widget _buildDpadButton({
    required IconData icon,
    required VoidCallback onTap,
    required String label,
    bool isPrimary = false,
    bool isDanger = false,
    double size = 44,
  }) {
    Color bgColor;
    Color iconColor;
    
    if (isDanger) {
      bgColor = Colors.red.withOpacity(0.3);
      iconColor = Colors.redAccent;
    } else if (isPrimary) {
      bgColor = const Color(0xFF175C25).withOpacity(0.6);
      iconColor = Colors.white;
    } else {
      bgColor = Colors.white.withOpacity(0.15);
      iconColor = Colors.white;
    }

    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: bgColor,
              shape: BoxShape.circle,
              border: Border.all(
                color: isDanger ? Colors.redAccent.withOpacity(0.5) : Colors.white.withOpacity(0.3),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(icon, color: iconColor, size: size * 0.45),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: isDanger ? Colors.redAccent : Colors.white.withOpacity(0.8),
              fontSize: 9,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}