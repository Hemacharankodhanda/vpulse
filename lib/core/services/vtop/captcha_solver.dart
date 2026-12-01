import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;

/// Automatic Neural-Network Solver for VIT-AP VTOP CAPTCHA.
///
/// Ported directly from the production-proven architecture in `vitap_student_app`
/// (`rust/src/api/vtop/captcha_solver.rs` and `weights.json`).
///
/// Solves live 200x40 VTOP CAPTCHAs in ~15ms with >95% accuracy by:
/// 1. Applying color saturation extraction.
/// 2. Slicing into 6 character windows.
/// 3. Normalizing and binarizing character bitmaps.
/// 4. Computing dot product against 528x32 pre-trained weights and 32 biases.
/// 5. Finding the argmax over the 32-character alphabet.
class VtopCaptchaSolver {
  static VtopCaptchaSolver? _instance;
  static const String labelTxt = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  final List<List<double>> weights;
  final List<double> biases;

  VtopCaptchaSolver._({required this.weights, required this.biases});

  static VtopCaptchaSolver get instance {
    if (_instance == null) {
      throw StateError(
        'VtopCaptchaSolver is not initialized. Call await VtopCaptchaSolver.init() first.',
      );
    }
    return _instance!;
  }

  static bool get isInitialized => _instance != null;

  /// Loads the pre-trained weights from `assets/captcha/weights.json`.
  static Future<VtopCaptchaSolver> init({String? jsonOverride}) async {
    if (_instance != null && jsonOverride == null) {
      return _instance!;
    }

    String rawJson;
    if (jsonOverride != null) {
      rawJson = jsonOverride;
    } else {
      try {
        rawJson = await rootBundle.loadString('assets/captcha/weights.json');
      } catch (_) {
        // Fallback for tests running outside Flutter asset harness
        final file = File('assets/captcha/weights.json');
        if (await file.exists()) {
          rawJson = await file.readAsString();
        } else {
          final altFile = File('d:/projects/vmte/vitap_pulse/assets/captcha/weights.json');
          if (await altFile.exists()) {
            rawJson = await altFile.readAsString();
          } else {
            rethrow;
          }
        }
      }
    }

    final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
    final rawWeights = decoded['weights'] as List<dynamic>;
    final weights = rawWeights.map((row) {
      return (row as List<dynamic>).map((e) => (e as num).toDouble()).toList();
    }).toList();

    final rawBiases = decoded['biases'] as List<dynamic>;
    final biases = rawBiases.map((e) => (e as num).toDouble()).toList();

    _instance = VtopCaptchaSolver._(weights: weights, biases: biases);
    return _instance!;
  }

  /// Solves a CAPTCHA from a raw base64 data URI string or raw base64 string.
  String solveFromBase64(String base64Data) {
    final cleanB64 = base64Data.contains(',') ? base64Data.split(',').last : base64Data;
    var sanitized = cleanB64.replaceAll(RegExp(r'\s+'), '').replaceAll('=', '');
    final mod = sanitized.length % 4;
    if (mod > 0) {
      sanitized += '=' * (4 - mod);
    }
    final bytes = base64Decode(sanitized);
    return solveFromBytes(bytes);
  }

  /// Solves a CAPTCHA directly from decoded image bytes.
  String solveFromBytes(Uint8List bytes) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      throw const FormatException('Failed to decode VTOP CAPTCHA image bytes.');
    }

    final width = decoded.width;
    final height = decoded.height;

    // Saturation filter (mirrors saturation() in vitap_student_app)
    final List<int> saturate = [];
    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        final pixel = decoded.getPixel(x, y);
        final r = pixel.r.toDouble();
        final g = pixel.g.toDouble();
        final b = pixel.b.toDouble();
        final maxVal = max(r, max(g, b));
        final minVal = min(r, min(g, b));
        if (maxVal > 0) {
          saturate.add(((maxVal - minVal) * 255.0 / maxVal).round());
        } else {
          saturate.add(0);
        }
      }
    }

    // 2D image matrix [40][200]
    final List<List<int>> blsData = List.generate(40, (i) {
      final start = i * 200;
      if (start + 200 <= saturate.length) {
        return saturate.sublist(start, start + 200);
      }
      return List.filled(200, 0);
    });

    final StringBuffer out = StringBuffer();

    // Slices for each of the 6 letters/digits
    for (int i = 0; i < 6; i++) {
      final x1 = (i + 1) * 25 + 2;
      final y1 = 7 + 5 * (i % 2) + 1;
      final x2 = (i + 2) * 25 + 1;
      final y2 = 35 - 5 * ((i + 1) % 2);

      final List<List<int>> charImg = [];
      for (int y = y1; y < y2 && y < blsData.length; y++) {
        if (x1 < blsData[y].length && x2 <= blsData[y].length) {
          charImg.add(blsData[y].sublist(x1, x2));
        }
      }

      if (charImg.isEmpty) continue;

      // pre_img: compute average and binarize
      double avg = 0.0;
      int totalPixels = 0;
      for (final row in charImg) {
        for (final pixel in row) {
          avg += pixel;
          totalPixels++;
        }
      }
      avg = totalPixels > 0 ? (avg / totalPixels) : 0.0;

      final List<double> flattened = [];
      for (final row in charImg) {
        for (final pixel in row) {
          flattened.add(pixel > avg ? 1.0 : 0.0);
        }
      }

      // Matrix dot product + biases: (1 x 528) dot (528 x 32) + (32)
      int maxIdx = 0;
      double maxScore = -double.infinity;

      for (int col = 0; col < 32; col++) {
        double sum = biases[col];
        for (int k = 0; k < flattened.length && k < weights.length; k++) {
          if (flattened[k] == 1.0) {
            sum += weights[k][col];
          }
        }
        if (sum > maxScore) {
          maxScore = sum;
          maxIdx = col;
        }
      }

      out.write(labelTxt[maxIdx]);
    }

    return out.toString();
  }
}
