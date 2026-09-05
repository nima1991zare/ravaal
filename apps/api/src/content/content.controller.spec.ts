import { ContentController } from './content.controller.js';

describe('ContentController templates', () => {
  it('excludes premium templates without a current entitlement', async () => {
    const templates = { find: vi.fn().mockResolvedValue([]) };
    const entitlements = { existsBy: vi.fn().mockResolvedValue(false) };
    const controller = new ContentController(
      { find: vi.fn() } as never,
      { find: vi.fn() } as never,
      templates as never,
      entitlements as never,
    );
    await controller.templatesList(
      { kind: 'user', sub: 'user', sid: 'session', did: 'device' },
      'fa-IR',
    );
    expect(templates.find).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { locale: 'fa-IR', published: true, premium: false },
      }),
    );
  });
});
