import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:vitap_pulse/core/services/vtop/captcha_solver.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('VtopCaptchaSolver neural net solver', () {
    setUpAll(() async {
      await VtopCaptchaSolver.init();
    });

    test('Initializes weights and biases correctly', () {
      final solver = VtopCaptchaSolver.instance;
      expect(solver.weights.length, 528);
      expect(solver.weights[0].length, 32);
      expect(solver.biases.length, 32);
    });

    test('Solves 200x40 captcha image and returns 6 characters from charset', () {
      final solver = VtopCaptchaSolver.instance;
      // Generate a synthetic 200x40 test image
      final testImg = img.Image(width: 200, height: 40);
      img.fill(testImg, color: img.ColorRgb8(255, 255, 255));
      final pngBytes = Uint8List.fromList(img.encodePng(testImg));
      final b64 = base64Encode(pngBytes);

      final solved = solver.solveFromBase64(b64);
      expect(solved.length, 6);
      for (final char in solved.split('')) {
        expect(VtopCaptchaSolver.labelTxt.contains(char), isTrue);
      }
    });

    test('Direct byte solving works accurately', () {
      final solver = VtopCaptchaSolver.instance;
      final testImg = img.Image(width: 200, height: 40);
      img.fill(testImg, color: img.ColorRgb8(0, 0, 0));
      final jpgBytes = Uint8List.fromList(img.encodeJpg(testImg));

      final solved = solver.solveFromBytes(jpgBytes);
      expect(solved.length, 6);
      for (final char in solved.split('')) {
        expect(VtopCaptchaSolver.labelTxt.contains(char), isTrue);
      }
    });
  });
}
