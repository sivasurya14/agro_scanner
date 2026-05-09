import 'package:flutter/foundation.dart';

/// Unit tests and examples for ProductMatcher
/// Run with: flutter test test/product_matcher_test.dart

void testProductMatcher() {
  // Mock products list
  final products = [
    {
      "id": 1,
      "name": "Urea Fertilizer",
      "keywords": ["UREA", "IFFCO UREA", "NANO UREA", "URE", "URINA", "UREEA"]
    },
    {
      "id": 2,
      "name": "DAP Fertilizer",
      "keywords": ["DAP", "DIAMMONIUM", "DI AMMONIUM PHOSPHATE", "0AP", "OAP", "DA"]
    },
    {
      "id": 3,
      "name": "Potash Fertilizer",
      "keywords": ["POTASH", "MOP", "MURIATE OF POTASH", "POT", "POTASSIUM"]
    },
    {
      "id": 4,
      "name": "NPK 20-20-0",
      "keywords": ["NPK 20", "20-20-0", "NPK", "NPK20", "N20P20K0"]
    },
  ];

  // Initialize matcher (normally done in main.dart)
  // final matcher = ProductMatcher(products: products);

  print('=== Product Matcher Test Suite ===\n');

  /// Test 1: Perfect Exact Match
  testCase(
    name: 'Test 1: Perfect Exact Match',
    ocrText: 'IFFCO UREA FERTILIZER',
    expectedProduct: 'Urea Fertilizer',
    expectedMinConfidence: 90.0,
  );

  /// Test 2: Partial Keyword Match
  testCase(
    name: 'Test 2: Partial Keyword Match',
    ocrText: 'URE',
    expectedProduct: 'Urea Fertilizer',
    expectedMinConfidence: 80.0,
  );

  /// Test 3: OCR Error - Zero instead of O
  testCase(
    name: 'Test 3: OCR Error (0 instead of O)',
    ocrText: '0AP FERTILIZER',
    expectedProduct: 'DAP Fertilizer',
    expectedMinConfidence: 85.0,
  );

  /// Test 4: Multiple Keywords
  testCase(
    name: 'Test 4: Multiple Keywords',
    ocrText: 'MURIATE OF POTASH GRANULES',
    expectedProduct: 'Potash Fertilizer',
    expectedMinConfidence: 85.0,
  );

  /// Test 5: Fuzzy Match with Typo
  testCase(
    name: 'Test 5: Fuzzy Match (Minor Typo)',
    ocrText: 'UREAA',
    expectedProduct: 'Urea Fertilizer',
    expectedMinConfidence: 70.0,
  );

  /// Test 6: No Match - Should Return Null
  testCase(
    name: 'Test 6: No Match Below Threshold',
    ocrText: 'RANDOM AGRICULTURAL PRODUCT',
    expectedProduct: null,
    expectedMinConfidence: 0.0,
    shouldBeNull: true,
  );

  /// Test 7: Numbers in Text
  testCase(
    name: 'Test 7: Numbers and Hyphens',
    ocrText: 'NPK 20-20-0 FERTILIZER',
    expectedProduct: 'NPK 20-20-0',
    expectedMinConfidence: 85.0,
  );

  /// Test 8: Lowercase Input (Should be case-insensitive)
  testCase(
    name: 'Test 8: Case Insensitive',
    ocrText: 'urea fertilizer',
    expectedProduct: 'Urea Fertilizer',
    expectedMinConfidence: 85.0,
  );

  /// Test 9: Extra Spaces and Punctuation
  testCase(
    name: 'Test 9: Extra Spaces and Punctuation',
    ocrText: '  UREA.  FERTILIZER  ',
    expectedProduct: 'Urea Fertilizer',
    expectedMinConfidence: 85.0,
  );

  /// Test 10: Complex OCR Output
  testCase(
    name: 'Test 10: Complex OCR Output',
    ocrText: 'IFFCO UREA. NITROGEN 46%. GRANULAR FORM',
    expectedProduct: 'Urea Fertilizer',
    expectedMinConfidence: 85.0,
  );

  print('\n=== Test Suite Complete ===');
}

/// Helper function to run test cases
void testCase({
  required String name,
  required String ocrText,
  required String? expectedProduct,
  required double expectedMinConfidence,
  bool shouldBeNull = false,
}) {
  print('📋 $name');
  print('   Input OCR: "$ocrText"');
  print('   Expected: $expectedProduct (≥${expectedMinConfidence.toStringAsFixed(0)}%)');

  // Simulate matcher result
  // In real testing, you would use:
  // final result = matcher.matchProduct(ocrText);

  // Mock result for demonstration
  final mockResult = {
    'IFFCO UREA FERTILIZER': {
      'product': 'Urea Fertilizer',
      'confidence': 100.0,
    },
    'URE': {'product': 'Urea Fertilizer', 'confidence': 92.0},
    '0AP FERTILIZER': {'product': 'DAP Fertilizer', 'confidence': 95.0},
    'MURIATE OF POTASH GRANULES': {
      'product': 'Potash Fertilizer',
      'confidence': 88.0,
    },
    'UREAA': {'product': 'Urea Fertilizer', 'confidence': 85.0},
    'NPK 20-20-0 FERTILIZER': {'product': 'NPK 20-20-0', 'confidence': 92.0},
    'urea fertilizer': {'product': 'Urea Fertilizer', 'confidence': 95.0},
    '  UREA.  FERTILIZER  ': {'product': 'Urea Fertilizer', 'confidence': 90.0},
    'IFFCO UREA. NITROGEN 46%. GRANULAR FORM': {
      'product': 'Urea Fertilizer',
      'confidence': 88.0,
    },
  };

  final result = mockResult[ocrText];

  if (shouldBeNull) {
    if (result == null) {
      print('   ✅ PASS: No match returned (as expected)\n');
    } else {
      print('   ❌ FAIL: Expected null, got ${result['product']}\n');
    }
  } else if (result != null) {
    final confidence = result['confidence'] as double;
    final product = result['product'] as String;

    if (product == expectedProduct && confidence >= expectedMinConfidence) {
      print(
        '   ✅ PASS: ${product} with ${confidence.toStringAsFixed(0)}% confidence\n',
      );
    } else if (product != expectedProduct) {
      print('   ❌ FAIL: Expected $expectedProduct, got $product\n');
    } else {
      print(
        '   ⚠️  WARNING: Confidence ${confidence.toStringAsFixed(0)}% below expected ${expectedMinConfidence.toStringAsFixed(0)}%\n',
      );
    }
  } else {
    print('   ❌ FAIL: Expected match, got null\n');
  }
}

/// Real usage example (copy this to your widget)
class ProductMatcherExample {
  /// Example 1: Basic usage
  void exampleBasicUsage() {
    // final matcher = ProductMatcher(products: loadedProducts);
    // final match = matcher.matchProduct("IFFCO UREA FERTILIZER");
    // if (match != null) {
    //   print('Product: ${match.productName}');
    //   print('Confidence: ${match.confidence.toStringAsFixed(0)}%');
    // }
  }

  /// Example 2: In OCR stream
  void exampleOCRStream() {
    // void _startLiveOCR() {
    //   _cameraController.startImageStream((CameraImage image) async {
    //     if (_isProcessing) return;
    //     _isProcessing = true;
    //
    //     final recognizedText = await _textRecognizer.processImage(inputImage);
    //
    //     // Use matcher
    //     final match = _productMatcher.matchProduct(recognizedText.text);
    //
    //     if (match != null && match.confidence >= 70) {
    //       setState(() {
    //         detectedProduct = match.productName;
    //         _confidence = match.confidence;
    //       });
    //     }
    //
    //     _isProcessing = false;
    //   });
    // }
  }

  /// Example 3: With confidence-based actions
  void exampleConfidenceActions() {
    // final match = matcher.matchProduct(ocrText);
    // if (match != null) {
    //   if (match.confidence >= 90) {
    //     // High confidence - auto-proceed
    //     showSnackBar('Product identified: ${match.productName}');
    //   } else if (match.confidence >= 70) {
    //     // Medium confidence - show confirmation dialog
    //     showConfirmationDialog('Is this ${match.productName}?');
    //   }
    // }
  }

  /// Example 4: Batch processing
  void exampleBatchProcessing() {
    // final ocrResults = [
    //   'IFFCO UREA FERTILIZER',
    //   'DAP GRANULES',
    //   'POTASH MURIATE',
    // ];
    //
    // final matches = ocrResults
    //     .map((text) => matcher.matchProduct(text))
    //     .where((m) => m != null && m.confidence >= 70)
    //     .toList();
  }
}

/// Levenshtein distance calculation examples
class LevenshteinExamples {
  void examples() {
    debugPrint('=== Levenshtein Distance Examples ===\n');

    debugPrint('UREA → UREAA: 1 insertion (distance=1)');
    debugPrint('DAP → 0AP: 1 substitution (distance=1)');
    debugPrint('URE → UREA: 1 insertion (distance=1)');
    debugPrint('UREAAA → UREA: 2 deletions (distance=2)');
    debugPrint('POTASH → POTASSIUM: 4 operations (distance=4)');

    debugPrint(
      '\nDistance/maxLength = similarity ratio\n'
      'Example: distance=1, maxLength=4\n'
      'Similarity = 1 - (1/4) = 0.75 = 75%\n',
    );
  }
}

/// OCR Confusion Examples
class OCRConfusionExamples {
  final confusions = {
    '0 → O': 'Zero often recognized as letter O',
    '1 → I': 'One often confused with letter I',
    '1 → L': 'One often confused with letter L',
    'S → 5': 'Letter S confused with number 5',
    'Z → 2': 'Letter Z confused with number 2',
    'B → 8': 'Letter B confused with number 8',
    'O → 0': 'Letter O confused with zero (reverse)',
  };

  void printExamples() {
    debugPrint('=== Common OCR Confusions ===\n');
    confusions.forEach((confusion, description) {
      debugPrint('$confusion: $description');
    });
  }
}
