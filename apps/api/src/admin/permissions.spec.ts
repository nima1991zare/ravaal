import { ADMIN_PERMISSIONS, effectivePermissions } from './permissions.js';

describe('admin permission policy', () => {
  it('derives panel and guard permissions from one role matrix', () => {
    expect(effectivePermissions(['content'])).toEqual(
      expect.arrayContaining([
        'flags:read',
        'versions:read',
        'templates:read',
        'templates:write',
        'campaigns:write',
      ]),
    );
    expect(effectivePermissions(['content'])).not.toContain('flags:write');
    expect(effectivePermissions(['owner'])).toEqual([...ADMIN_PERMISSIONS]);
  });
});
