import 'package:flutter/foundation.dart';

/// ProductMatch result with confidence score
class ProductMatch {
  final String productName;
  final double confidence;
  final String matchedKeyword;

  ProductMatch({
    required this.productName,
    required this.confidence,
    required this.matchedKeyword,
  });

  @override
  String toString() =>
      'ProductMatch(name: $productName, confidence: ${confidence.toStringAsFixed(0)}%)';
}

/// Advanced product matching service with fuzzy matching and typo tolerance
class ProductMatcher {
  /// Minimum confidence threshold (0-100)
  static const double minConfidenceThreshold = 70.0;

  /// Maximum Levenshtein distance ratio allowed
  static const double maxDistanceRatio = 0.4;

  /// List of products with keywords
  final List<Map<String, dynamic>> products;

  ProductMatcher({required this.products});

  /// Main matching function - returns best match with confidence
  ProductMatch? matchProduct(String ocrText) {
    if (ocrText.isEmpty) return null;

    final cleanText = ocrText.toUpperCase().trim();
    final textTokens = _tokenize(cleanText);

    if (textTokens.isEmpty) return null;

    ProductMatch? bestMatch;
    double highestConfidence = 0.0;

    for (final product in products) {
      final productName = product['name'] as String;
      final keywords = (product['keywords'] as List<dynamic>)
          .map((k) => k.toString().toUpperCase())
          .toList();

      // Try exact match first (fastest)
      for (final keyword in keywords) {
        if (cleanText.contains(keyword)) {
          final confidence = _calculateExactMatchConfidence(cleanText, keyword);
          if (confidence > highestConfidence) {
            highestConfidence = confidence;
            bestMatch = ProductMatch(
              productName: productName,
              confidence: confidence,
              matchedKeyword: keyword,
            );
          }
        }
      }

      // Try fuzzy matching (if no exact match yet)
      if (highestConfidence < minConfidenceThreshold) {
        for (final keyword in keywords) {
          for (final token in textTokens) {
            final confidence = _fuzzyMatch(token, keyword);
            if (confidence > highestConfidence) {
              highestConfidence = confidence;
              bestMatch = ProductMatch(
                productName: productName,
                confidence: confidence,
                matchedKeyword: keyword,
              );
            }
          }
        }
      }
    }

    // Return match only if confidence exceeds threshold
    if (bestMatch != null && bestMatch.confidence >= minConfidenceThreshold) {
      return bestMatch;
    }

    return null;
  }

  /// Tokenize text into meaningful chunks
  List<String> _tokenize(String text) {
    // Split by spaces and special characters, remove empty tokens
    return text
        .split(RegExp(r'[\s\-_.(),]+'))
        .where((token) => token.isNotEmpty && token.length > 2)
        .toList();
  }

  /// Calculate confidence for exact matches
  double _calculateExactMatchConfidence(String ocrText, String keyword) {
    final ratio = keyword.length / ocrText.length;
    // Longer keywords in shorter text = higher confidence
    // Cap at 100%
    return (ratio * 100).clamp(0.0, 100.0);
  }

  /// Fuzzy matching using Levenshtein distance with character similarity
  ///
  /// Returns confidence score 0-100
  /// - 100: Perfect match
  /// - 90+: Excellent match (minor typos)
  /// - 80+: Good match (OCR errors)
  /// - 70+: Acceptable match (some variations)
  /// - <70: No match
  double _fuzzyMatch(String source, String target) {
    source = source.toUpperCase();
    target = target.toUpperCase();

    // If lengths differ significantly, likely not a match
    final lengthDiff = (source.length - target.length).abs();
    if (lengthDiff > target.length * 0.5) {
      return 0.0;
    }

    // Use combination of methods for better accuracy
    final levenshteinScore = _levenshteinSimilarity(source, target);
    final substringBonus = _substringBonus(source, target);
    final characterMatchScore = _characterMatchScore(source, target);

    // Weighted average for robust matching
    final finalScore = (levenshteinScore * 0.6) +
        (substringBonus * 0.2) +
        (characterMatchScore * 0.2);

    return finalScore.clamp(0.0, 100.0);
  }

  /// Calculate similarity using Levenshtein distance
  /// Returns 0-100 confidence score
  double _levenshteinSimilarity(String s1, String s2) {
    final distance = _levenshteinDistance(s1, s2);
    final maxLength = max(s1.length, s2.length);

    if (maxLength == 0) return 100.0;

    // Convert distance to similarity percentage
    final similarity = 1.0 - (distance / maxLength);
    return similarity * 100.0;
  }

  /// Levenshtein distance (edit distance) - minimum edits to transform s1 to s2
  int _levenshteinDistance(String s1, String s2) {
    final matrix = List<List<int>>.generate(
      s1.length + 1,
      (i) => List<int>.generate(s2.length + 1, (j) => 0),
    );

    // Initialize first column and row
    for (int i = 0; i <= s1.length; i++) {
      matrix[i][0] = i;
    }
    for (int j = 0; j <= s2.length; j++) {
      matrix[0][j] = j;
    }

    // Fill matrix
    for (int i = 1; i <= s1.length; i++) {
      for (int j = 1; j <= s2.length; j++) {
        final cost = s1[i - 1] == s2[j - 1] ? 0 : 1;
        matrix[i][j] = min(
          min(
            matrix[i - 1][j] + 1,     // deletion
            matrix[i][j - 1] + 1,     // insertion
          ),
          matrix[i - 1][j - 1] + cost, // substitution
        );
      }
    }

    return matrix[s1.length][s2.length];
  }

  /// Bonus for substring matches
  /// Example: "UREA" is substring of "IFFCO UREA"
  double _substringBonus(String source, String target) {
    if (target.contains(source)) {
      // Longer substring matches = higher bonus
      final ratio = source.length / target.length;
      return ratio * 100.0;
    }
    return 0.0;
  }

  /// Score based on matching character positions
  /// Helps identify common OCR errors like 0/O, 1/I, etc.
  double _characterMatchScore(String s1, String s2) {
    final minLength = min(s1.length, s2.length);
    if (minLength == 0) return 0.0;

    int matches = 0;
    for (int i = 0; i < minLength; i++) {
      if (_isSimilarCharacter(s1[i], s2[i])) {
        matches++;
      }
    }

    return (matches / minLength) * 100.0;
  }

  /// Check if characters are similar (handles common OCR confusions)
  bool _isSimilarCharacter(String c1, String c2) {
    if (c1 == c2) return true;

    // Common OCR confusions
    const confusions = {
      '0': ['O', 'Q'],
      'O': ['0', 'Q'],
      '1': ['I', 'L'],
      'I': ['1', 'L'],
      'L': ['1', 'I'],
      'S': ['5'],
      '5': ['S'],
      'Z': ['2'],
      '2': ['Z'],
      'B': ['8'],
      '8': ['B'],
    };

    final similar = confusions[c1] ?? [];
    return similar.contains(c2);
  }

  /// Helper to get max value
  int max(int a, int b) => a > b ? a : b;

  /// Helper to get min value
  int min(int a, int b) => a < b ? a : b;
}
