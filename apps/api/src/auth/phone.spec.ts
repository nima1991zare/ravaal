import { BadRequestException } from '@nestjs/common';
import { maskPhone, normalizeIranianPhone } from './phone.js';

describe('phone normalization', () => {
  it.each([
    ['09123456789', '+989123456789'],
    ['+989123456789', '+989123456789'],
    ['00989123456789', '+989123456789'],
    ['۰۹۱۲۳۴۵۶۷۸۹', '+989123456789'],
    ['٠٩١٢٣٤٥٦٧٨٩', '+989123456789'],
  ])('normalizes %s', (input, expected) =>
    expect(normalizeIranianPhone(input)).toBe(expected),
  );

  it('rejects non-mobile and malformed values', () => {
    expect(() => normalizeIranianPhone('02112345678')).toThrow(
      BadRequestException,
    );
  });

  it('masks a normalized phone', () =>
    expect(maskPhone('+989123456789')).toBe('+9891***789'));
});
