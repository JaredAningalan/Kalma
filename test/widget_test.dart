
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kalma/theme/palette.dart';

void main() {
  group('Kalma Theme Tests', () {
    test('Light theme can be created successfully', () {
      final theme = AppTheme.light();

      expect(theme, isA<ThemeData>());
      expect(theme.brightness, Brightness.light);
    });

    test('Dark theme can be created successfully', () {
      final theme = AppTheme.dark();

      expect(theme, isA<ThemeData>());
      expect(theme.brightness, Brightness.dark);
    });
  });
}
