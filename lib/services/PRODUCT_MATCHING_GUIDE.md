# Advanced Product Matching System

## Overview

The ProductMatcher service provides intelligent product identification with:
- **Fuzzy Matching**: Handle OCR errors and variations
- **Typo Tolerance**: Common OCR confusions (0/O, 1/I, etc.)
- **Confidence Scoring**: 0-100% match reliability
- **Lightweight & Fast**: No AI/ML overhead, optimized for real-time scanning

## Architecture

### ProductMatcher Class

Located in `lib/services/product_matcher.dart`

```dart
// Initialize
final matcher = ProductMatcher(products: productsList);

// Match OCR text
ProductMatch? match = matcher.matchProduct(ocrText);

// Access results
if (match != null) {
  print('Product: ${match.productName}');
  print('Confidence: ${match.confidence.toStringAsFixed(0)}%');
  print('Matched Keyword: ${match.matchedKeyword}');
}
```

## Matching Algorithm

### 1. **Exact Matching** (Fastest)
- Checks if keyword exists in OCR text
- Returns confidence based on match ratio
- Examples:
  - OCR: "IFFCO UREA FERTILIZER" → Keyword: "UREA" → 100%

### 2. **Fuzzy Matching** (When exact fails)
- Uses Levenshtein distance for similarity
- Handles typos and OCR errors
- Examples:
  - OCR: "URE" → Keyword: "UREA" → ~85% (one character insertion)
  - OCR: "UREAA" → Keyword: "UREA" → ~90% (one character substitution)
  - OCR: "DAF" → Keyword: "DAP" → ~95% (one character substitution)

### 3. **Character Confusion Handling**
- Common OCR confusions:
  - `0` ↔ `O` (zero vs letter O)
  - `1` ↔ `I` ↔ `L` (one vs I vs L)
  - `5` ↔ `S` (five vs S)
  - `2` ↔ `Z` (two vs Z)
  - `B` ↔ `8` (B vs eight)

### 4. **Confidence Calculation**
Weighted average of three factors:
- **60%**: Levenshtein similarity
- **20%**: Substring matching bonus
- **20%**: Character-by-character matching

### 5. **Minimum Threshold**
- Default: 70% (configurable)
- Matches below threshold are rejected
- Prevents false positives

## Usage Examples

### Example 1: Perfect Match
```
OCR Text: "IFFCO UREA FERTILIZER"
Product Keywords: ["UREA", "IFFCO UREA", "URE"]

Match: "UREA" (substring found)
Result: 100% confidence → Product: "Urea Fertilizer"
```

### Example 2: Fuzzy Match (OCR Error)
```
OCR Text: "0AP FERTILIZER"  (0 = zero instead of O)
Product Keywords: ["DAP", "DIAMMONIUM", "0AP"]

Match: "0AP" (exact keyword with typo)
Result: 100% confidence → Product: "DAP Fertilizer"
```

### Example 3: Fuzzy Match (Partial Text)
```
OCR Text: "URE GRANULES"  (partial keyword)
Product Keywords: ["UREA", "IFFCO UREA", "URE"]

Match: "URE" with character matching
Result: ~92% confidence → Product: "Urea Fertilizer"
```

### Example 4: Multiple Keywords
```
OCR Text: "MURIATE OF POTASH"
Product Keywords: ["POTASH", "MOP", "MURIATE OF POTASH"]

Match: "MURIATE OF POTASH" (full match)
Result: 100% confidence → Product: "Potash Fertilizer"
```

## Integration in main.dart

```dart
// Initialize products and matcher
late ProductMatcher _productMatcher;

void loadProducts() async {
  final data = json.decode(response);
  products = List<Map<String, dynamic>>.from(data);
  _productMatcher = ProductMatcher(products: products);
}

// Use in OCR processing
void _startLiveOCR() {
  _cameraController.startImageStream((CameraImage image) async {
    final recognizedText = await _textRecognizer.processImage(inputImage);
    
    // Match with confidence
    final match = _productMatcher.matchProduct(recognizedText.text);
    
    if (match != null && match.confidence >= 70) {
      setState(() {
        detectedProduct = match.productName;
        _confidence = match.confidence;
      });
    }
  });
}
```

## JSON Structure

```json
[
  {
    "id": 1,
    "name": "Urea Fertilizer",
    "keywords": ["UREA", "IFFCO UREA", "NANO UREA", "URE", "URINA"]
  },
  {
    "id": 2,
    "name": "DAP Fertilizer",
    "keywords": ["DAP", "DIAMMONIUM", "0AP", "OAP"]
  }
]
```

## Performance Optimization

### Real-time Processing
- Frame skipping: Skip frames if processing is busy
- Single threaded: No heavy background tasks
- Direct binary processing: No file I/O overhead

### Memory Efficient
- Reuse ProductMatcher instance
- Tokenize only when needed
- No caching of results (fresh each frame)

### Levenshtein Distance Optimization
- Early exit: Length check before computation
- Dynamic programming: O(n*m) time complexity
- Minimal space: O(n) stack frames

## Customization

### Adjust Confidence Threshold
```dart
// In ProductMatcher class
static const double minConfidenceThreshold = 75.0; // Change from 70.0
```

### Add Product Keywords
```json
{
  "id": 16,
  "name": "Your Product",
  "keywords": ["KEYWORD1", "KEYWORD2", "KEYWORD3"]
}
```

### Modify Confidence Weights
```dart
// In _fuzzyMatch method
final finalScore = (levenshteinScore * 0.7) +  // 70% instead of 60%
                   (substringBonus * 0.15) +
                   (characterMatchScore * 0.15);
```

## Debugging

```dart
// Enable debug logging in main.dart
debugPrint('Match: ${match.productName} (${match.confidence.toStringAsFixed(0)}%) from "$allText"');
```

### UI Feedback
- **Green**: 90%+ confidence (excellent match)
- **Light Green**: 80%+ confidence (good match)
- **Orange**: 70%+ confidence (acceptable match)
- **Red**: Below 70% (no match)

## Testing

### Test Cases
```dart
// Test 1: Perfect match
matchProduct("UREA") → 100% confidence

// Test 2: Partial match
matchProduct("URE") → ~92% confidence

// Test 3: OCR error (0 instead of O)
matchProduct("0AP") → ~100% confidence

// Test 4: Multiple errors
matchProduct("DAF FERTILISER") → ~85% confidence (DAF→DAP, FERTILISER→FERTILIZER)

// Test 5: No match
matchProduct("RANDOM TEXT") → null (below 70% threshold)
```

## Best Practices

1. **Keyword Selection**: Include common variations and OCR errors
2. **Confidence Threshold**: Adjust based on your accuracy needs
3. **Product Names**: Keep them concise and clear for UI display
4. **Testing**: Test with real OCR output from your camera
5. **Maintenance**: Add new keywords as OCR errors are discovered

## Troubleshooting

### Low Confidence Scores
- Add more keyword variations to JSON
- Include common OCR errors in keywords
- Check camera focus and lighting

### False Positives
- Increase confidence threshold
- Add more specific keywords
- Remove overly generic keywords

### Performance Issues
- Increase frame skip interval
- Reduce product list size
- Profile with real OCR data

## Future Enhancements

1. Machine learning confidence calibration
2. Historical accuracy tracking
3. User feedback loop for continuous improvement
4. Multi-language support
5. Category-based product matching
