import 'package:flutter_test/flutter_test.dart';
import 'package:wish_finder/models.dart';

void main() {
  test('Email must be a @gmail.com address', () {
    expect(validateGmail('abc123@gmail.com'), isNull);
    expect(validateGmail('abc123@yahoo.com'), isNotNull);
    expect(validateGmail(''), isNotNull);
  });

  test('Username must contain at least one letter', () {
    expect(validateUsername('user123'), isNull);
    expect(validateUsername('123a'), isNull);
    expect(validateUsername('123456'), isNotNull);
  });

  test('Number formatting', () {
    expect(withCommas(1234567), '1,234,567');
    expect(formatBig(1500000), '1.5 Million');
    expect(formatBig(999), '');
  });
}