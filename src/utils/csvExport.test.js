import { buildCsv } from './csvExport';

test('writes a header and rows, keeping negative numbers numeric', () => {
  expect(buildCsv(['Date', 'Net'], [['Total', -500]])).toBe('Date,Net\r\nTotal,-500\r\n');
});

test('quotes commas, quotes and newlines', () => {
  expect(buildCsv(['Note'], [['a, "b"\nc']])).toBe('Note\r\n"a, ""b""\nc"\r\n');
});

test.each(['=', '+', '-', '@', '|'])('neutralises text starting with %s', (c) => {
  expect(buildCsv(['Note'], [[`${c}1+1`]])).toBe(`Note\r\n'${c}1+1\r\n`);
});

test('handles empty values and Burmese text', () => {
  expect(buildCsv(['A', 'B', 'C'], [[null, undefined, 'အစားအသောက်']])).toBe('A,B,C\r\n,,အစားအသောက်\r\n');
});
