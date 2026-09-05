import { OfficialMyketClient } from './myket.client.js';
import { Environment } from '../config/environment.js';

const env = {
  myketBaseUrl: 'https://developer.myket.ir/api',
  myketPackageName: 'ir.example.app',
  myketServerToken: 'server-secret',
} as Environment;

describe('OfficialMyketClient', () => {
  afterEach(() => vi.unstubAllGlobals());

  it('calls official verification with server credentials and validates the response', async () => {
    const fetchMock = vi.fn().mockResolvedValue(
      new Response(
        JSON.stringify({
          purchaseState: 0,
          consumptionState: 0,
          productId: 'ravaal_premium_30d',
          packageName: 'ir.example.app',
          orderId: 'opaque',
        }),
        { status: 200, headers: { 'content-type': 'application/json' } },
      ),
    );
    vi.stubGlobal('fetch', fetchMock);
    const purchase = await new OfficialMyketClient(env).verify(
      'ravaal_premium_30d',
      'purchase-secret',
    );
    expect(purchase.purchaseState).toBe(0);
    expect(fetchMock).toHaveBeenCalledWith(
      'https://developer.myket.ir/api/applications/ir.example.app/purchases/products/ravaal_premium_30d/tokens/purchase-secret',
      expect.objectContaining({
        headers: expect.objectContaining({ 'X-Access-Token': 'server-secret' }),
      }),
    );
  });

  it('rejects a package mismatch', async () => {
    vi.stubGlobal(
      'fetch',
      vi.fn().mockResolvedValue(
        new Response(
          JSON.stringify({
            purchaseState: 0,
            consumptionState: 0,
            packageName: 'other',
            productId: 'ravaal_premium_30d',
            orderId: 'opaque',
          }),
          { status: 200 },
        ),
      ),
    );
    await expect(
      new OfficialMyketClient(env).verify(
        'ravaal_premium_30d',
        'purchase-secret',
      ),
    ).rejects.toThrow('PURCHASE_PACKAGE_MISMATCH');
  });

  it('calls consume only after requested', async () => {
    const fetchMock = vi
      .fn()
      .mockResolvedValue(new Response(null, { status: 204 }));
    vi.stubGlobal('fetch', fetchMock);
    await new OfficialMyketClient(env).consume(
      'ravaal_premium_30d',
      'purchase-secret',
    );
    expect(fetchMock).toHaveBeenCalledWith(
      expect.stringMatching(/\/consume$/),
      expect.objectContaining({ method: 'POST' }),
    );
  });

  it('fails closed on an incomplete provider response', async () => {
    vi.stubGlobal(
      'fetch',
      vi
        .fn()
        .mockResolvedValue(
          new Response(JSON.stringify({ purchaseState: 0 }), { status: 200 }),
        ),
    );
    await expect(
      new OfficialMyketClient(env).verify(
        'ravaal_premium_30d',
        'purchase-secret',
      ),
    ).rejects.toThrow('MYKET_RESPONSE_INVALID');
  });
});
