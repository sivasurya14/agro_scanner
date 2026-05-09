import 'dart:async';
import 'dart:convert';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'services/product_matcher.dart';

late List<CameraDescription> cameras;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  cameras = await availableCameras();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.green,
          brightness: Brightness.light,
        ),
      ),
      home: const ScannerScreen(),
    );
  }
}

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  late CameraController _cameraController;

  final TextRecognizer _textRecognizer =
      TextRecognizer(script: TextRecognitionScript.latin);

  bool _isProcessing = false;
  bool _autoFocusLocked = false;
  Offset? _focusPoint;
  DateTime? _lastFocusTime;

  String detectedProduct = "No Product";
  double _confidence = 0.0;
  Color _productColor = Colors.grey;

  late List<Map<String, dynamic>> products = [];
  late ProductMatcher _productMatcher;

  @override
  void initState() {
    super.initState();
    loadProducts();
    startCamera();
  }

  Future<void> loadProducts() async {
    try {
      final String response =
          await rootBundle.loadString('assets/products.json');
      final data = json.decode(response) as List<dynamic>;

      setState(() {
        products = List<Map<String, dynamic>>.from(data);
        _productMatcher = ProductMatcher(products: products);
      });

      debugPrint('Loaded ${products.length} products with keywords');
    } catch (e) {
      debugPrint('Error loading products: $e');
    }
  }

  Future<void> startCamera() async {
    _cameraController = CameraController(
      cameras[0],
      ResolutionPreset.max,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.nv21,
    );

    await _cameraController.initialize();
    await _cameraController.setFocusMode(FocusMode.auto);
    await _cameraController.setExposureMode(ExposureMode.auto);

    setState(() {});

    // Lock autofocus on center point initially
    _lockAutoFocus();

    // Start live OCR stream processing
    _startLiveOCR();
  }

  void _startLiveOCR() {
    _cameraController.startImageStream((CameraImage image) async {
      if (_isProcessing) return;

      _isProcessing = true;

      try {
        final inputImage = InputImage.fromBytes(
          bytes: image.planes[0].bytes,
          metadata: InputImageMetadata(
            size: Size(image.width.toDouble(), image.height.toDouble()),
            rotation: InputImageRotation.rotation0deg,
            format: InputImageFormat.nv21,
            bytesPerRow: image.planes[0].bytesPerRow,
          ),
        );

        final RecognizedText recognizedText =
            await _textRecognizer.processImage(inputImage);

        final allText = recognizedText.text;

        String foundProduct = "No Product";
        double confidence = 0.0;
        Color foundColor = Colors.grey;

        if (allText.isNotEmpty && products.isNotEmpty) {
          final match = _productMatcher.matchProduct(allText);

          if (match != null) {
            foundProduct = match.productName;
            confidence = match.confidence;
            foundColor = _getProductColor(match.productName);

            debugPrint(
              'Match: ${match.productName} (${confidence.toStringAsFixed(0)}%) from "$allText"',
            );
          }
        }

        if (mounted) {
          setState(() {
            detectedProduct = foundProduct;
            _confidence = confidence;
            _productColor = foundColor;
          });
        }
      } catch (e) {
        debugPrint('OCR Error: $e');
      }

      _isProcessing = false;
    });
  }

  @override
  void dispose() {
    _cameraController.stopImageStream().catchError((_) {});
    _cameraController.dispose();
    _textRecognizer.close();
    super.dispose();
  }

  Future<void> _handleTapToFocus(Offset tapPosition) async {
    try {
      final RenderBox renderBox = context.findRenderObject() as RenderBox;
      final size = renderBox.size;
      final offset = tapPosition;

      // Convert tap position to normalized coordinates (0-1)
      final double x = offset.dx / size.width;
      final double y = offset.dy / size.height;

      // Clamp values
      final normalizedX = x.clamp(0.0, 1.0);
      final normalizedY = y.clamp(0.0, 1.0);

      await _cameraController.setFocusPoint(Offset(normalizedX, normalizedY));
      await _cameraController.setExposurePoint(Offset(normalizedX, normalizedY));

      setState(() {
        _focusPoint = offset;
        _lastFocusTime = DateTime.now();
        _autoFocusLocked = true;
      });

      // Clear focus point indicator after 1 second
      Future.delayed(const Duration(seconds: 1), () {
        if (mounted) {
          setState(() {
            _focusPoint = null;
          });
        }
      });
    } catch (e) {
      debugPrint('Error focusing: $e');
    }
  }

  Future<void> _lockAutoFocus() async {
    try {
      // Focus on center of screen
      await _cameraController.setFocusPoint(const Offset(0.5, 0.5));
      await _cameraController.setExposurePoint(const Offset(0.5, 0.5));
      setState(() {
        _autoFocusLocked = true;
      });
    } catch (e) {
      debugPrint('Error locking autofocus: $e');
    }
  }

  /// Get color for product based on name
  Color _getProductColor(String productName) {
    const colors = {
      'Urea': Color(0xFFFF9800),
      'DAP': Color(0xFF2196F3),
      'Potash': Color(0xFF4CAF50),
      'NPK': Color(0xFF9C27B0),
      'Phosphate': Color(0xFFFF5722),
      'Sulphate': Color(0xFF00BCD4),
      'Zinc': Color(0xFFFFC107),
      'Gypsum': Color(0xFF795548),
      'Neem': Color(0xFF4CAF50),
    };

    for (final entry in colors.entries) {
      if (productName.toUpperCase().contains(entry.key.toUpperCase())) {
        return entry.value;
      }
    }

    return Colors.grey;
  }

  /// Get color based on confidence level
  Color _getConfidenceColor(double confidence) {
    if (confidence >= 90) return Colors.green;
    if (confidence >= 80) return Colors.lightGreen;
    if (confidence >= 70) return Colors.orange;
    return Colors.red;
  }

  @override
  Widget build(BuildContext context) {
    if (!_cameraController.value.isInitialized) {
      return Scaffold(
        body: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Colors.green.shade400, Colors.green.shade700],
            ),
          ),
          child: const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
                SizedBox(height: 16),
                Text(
                  "Initializing Camera...",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text(
          "Agro Scanner",
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 24,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.black26,
        elevation: 0,
      ),
      body: Column(
        children: [
          // Camera Preview with Overlay
          Expanded(
            flex: 4,
            child: GestureDetector(
              onTapDown: (details) {
                _handleTapToFocus(details.localPosition);
              },
              child: Stack(
                children: [
                  CameraPreview(_cameraController),
                  // Scanning Frame Overlay
                  Center(
                    child: Container(
                      width: 280,
                      height: 280,
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Colors.greenAccent,
                          width: 3,
                        ),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.greenAccent.withOpacity(0.5),
                            blurRadius: 15,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Focus Point Indicator
                  if (_focusPoint != null)
                    Positioned(
                      left: _focusPoint!.dx - 30,
                      top: _focusPoint!.dy - 30,
                      child: Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.yellow,
                            width: 2,
                          ),
                        ),
                        child: Center(
                          child: Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.yellow.withOpacity(0.5),
                            ),
                          ),
                        ),
                      ),
                    ),
                  // Autofocus Lock Indicator
                  Positioned(
                    top: 16,
                    right: 16,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: _autoFocusLocked
                            ? Colors.green.withOpacity(0.8)
                            : Colors.orange.withOpacity(0.8),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _autoFocusLocked
                                ? Icons.lock
                                : Icons.lock_open,
                            color: Colors.white,
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _autoFocusLocked ? "Locked" : "Tap to Focus",
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Scanning Instructions
                  Positioned(
                    bottom: 24,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(25),
                        ),
                        child: const Text(
                          "📷 Tap to focus • Point at label",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Product Detection Result Card
          Expanded(
            flex: 1,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.grey.shade100,
                    Colors.grey.shade200,
                  ],
                ),
              ),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Card(
                    elevation: 8,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            _productColor.withOpacity(0.1),
                            _productColor.withOpacity(0.05),
                          ],
                        ),
                        border: Border.all(
                          color: _productColor.withOpacity(0.3),
                          width: 2,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 12,
                            height: 60,
                            decoration: BoxDecoration(
                              color: _productColor,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Text(
                                  "Detected",
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                Text(
                                  detectedProduct,
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: _productColor,
                                  ),
                                ),
                                if (_confidence > 0)
                                  Text(
                                    'Confidence: ${_confidence.toStringAsFixed(0)}%',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: _getConfidenceColor(_confidence),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          _isProcessing
                              ? SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      _productColor,
                                    ),
                                  ),
                                )
                              : Icon(
                                  Icons.check_circle,
                                  color: _productColor,
                                  size: 28,
                                ),
                          const SizedBox(width: 16),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}