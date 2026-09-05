import { verifyTotp } from './crypto.js';

describe('TOTP', () => {
  it('validates the RFC secret in the current 30-second counter only', () => {
    expect(
      verifyTotp('GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ', '287082', 59_000),
    ).toBe(true);
    expect(
      verifyTotp('GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ', '000000', 59_000),
    ).toBe(false);
  });
});
