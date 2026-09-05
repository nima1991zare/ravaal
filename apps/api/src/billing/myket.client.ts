import {
  Inject,
  Injectable,
  ServiceUnavailableException,
  UnauthorizedException,
} from '@nestjs/common';
import { ENVIRONMENT } from '../config/environment.js';
import type { Environment } from '../config/environment.js';

export type MyketPurchase = {
  purchaseState: number;
  consumptionState: number;
  orderId: string;
  productId: string;
  packageName: string;
};

function parsePurchase(value: unknown): MyketPurchase {
  if (!value || typeof value !== 'object' || Array.isArray(value))
    throw new ServiceUnavailableException('MYKET_RESPONSE_INVALID');
  const item = value as Record<string, unknown>;
  if (
    !Number.isInteger(item.purchaseState) ||
    !Number.isInteger(item.consumptionState) ||
    typeof item.orderId !== 'string' ||
    !item.orderId ||
    typeof item.productId !== 'string' ||
    !item.productId ||
    typeof item.packageName !== 'string' ||
    !item.packageName
  ) {
    throw new ServiceUnavailableException('MYKET_RESPONSE_INVALID');
  }
  return item as MyketPurchase;
}

export const MYKET_CLIENT = Symbol('MYKET_CLIENT');
export interface MyketClient {
  verify(productId: string, purchaseToken: string): Promise<MyketPurchase>;
  consume(productId: string, purchaseToken: string): Promise<void>;
}

@Injectable()
export class OfficialMyketClient implements MyketClient {
  constructor(@Inject(ENVIRONMENT) private readonly env: Environment) {}

  private endpoint(productId: string, token: string): string {
    if (!this.env.myketPackageName)
      throw new ServiceUnavailableException('BILLING_NOT_CONFIGURED');
    return `${this.env.myketBaseUrl}/applications/${encodeURIComponent(this.env.myketPackageName)}/purchases/products/${encodeURIComponent(productId)}/tokens/${encodeURIComponent(token)}`;
  }

  private headers(): Record<string, string> {
    if (!this.env.myketServerToken)
      throw new ServiceUnavailableException('BILLING_NOT_CONFIGURED');
    return {
      'X-Access-Token': this.env.myketServerToken,
      accept: 'application/json',
    };
  }

  async verify(
    productId: string,
    purchaseToken: string,
  ): Promise<MyketPurchase> {
    let response: Response;
    try {
      response = await fetch(this.endpoint(productId, purchaseToken), {
        headers: this.headers(),
        signal: AbortSignal.timeout(7000),
      });
    } catch {
      throw new ServiceUnavailableException('MYKET_UNAVAILABLE');
    }
    if (response.status === 404 || response.status === 401)
      throw new UnauthorizedException('PURCHASE_NOT_VERIFIED');
    if (!response.ok)
      throw new ServiceUnavailableException('MYKET_UNAVAILABLE');
    let purchase: MyketPurchase;
    try {
      purchase = parsePurchase(await response.json());
    } catch (error) {
      if (error instanceof ServiceUnavailableException) throw error;
      throw new ServiceUnavailableException('MYKET_RESPONSE_INVALID');
    }
    if (purchase.purchaseState !== 0)
      throw new UnauthorizedException('PURCHASE_NOT_COMPLETED');
    if (purchase.productId !== productId)
      throw new UnauthorizedException('PURCHASE_PRODUCT_MISMATCH');
    if (purchase.packageName !== this.env.myketPackageName)
      throw new UnauthorizedException('PURCHASE_PACKAGE_MISMATCH');
    if (![0, 1].includes(purchase.consumptionState))
      throw new ServiceUnavailableException('MYKET_RESPONSE_INVALID');
    return purchase;
  }

  async consume(productId: string, purchaseToken: string): Promise<void> {
    let response: Response;
    try {
      response = await fetch(
        `${this.endpoint(productId, purchaseToken)}/consume`,
        {
          method: 'POST',
          headers: this.headers(),
          signal: AbortSignal.timeout(7000),
        },
      );
    } catch {
      throw new ServiceUnavailableException('MYKET_UNAVAILABLE');
    }
    if (![200, 204].includes(response.status))
      throw new ServiceUnavailableException('MYKET_CONSUME_FAILED');
    const body = await response.text();
    if (body) {
      try {
        const value = JSON.parse(body) as Record<string, unknown>;
        if (value.consumptionState !== 1) throw new Error('INVALID_STATE');
      } catch {
        throw new ServiceUnavailableException('MYKET_RESPONSE_INVALID');
      }
    }
  }
}
