import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/utils/csv_export.dart';

void main() {
  test('negative numbers stay numeric', () {
    expect(buildCsv(['Date', 'Net'], [['Total', -1200.0]]), 'Date,Net\nTotal,-1200.0\n');
  });

  test('text that looks like a formula is neutralised', () {
    for (final c in ['=', '+', '-', '@', '|']) {
      expect(buildCsv(['Note'], [['${c}1+1']]), "Note\n'${c}1+1\n");
    }
  });

  test('quotes special characters and keeps Burmese text', () {
    expect(buildCsv(['A', 'B', 'C'], [['a, "b"', null, 'အစားအသောက်']]),
        'A,B,C\n"a, ""b""",,အစားအသောက်\n');
  });
}
