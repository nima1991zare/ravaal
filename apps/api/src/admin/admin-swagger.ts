import { applyDecorators } from '@nestjs/common';
import {
  ApiBadRequestResponse,
  ApiConflictResponse,
  ApiHeader,
} from '@nestjs/swagger';

export function AdminIdempotentMutation() {
  return applyDecorators(
    ApiHeader({
      name: 'Idempotency-Key',
      required: true,
      description:
        'UUIDv4 scoped to the authenticated admin, canonical route, and request hash.',
      schema: { type: 'string', format: 'uuid' },
    }),
    ApiBadRequestResponse({
      description: 'Missing or invalid idempotency key or request body.',
    }),
    ApiConflictResponse({
      description: 'Key reused with a different request hash.',
    }),
  );
}
