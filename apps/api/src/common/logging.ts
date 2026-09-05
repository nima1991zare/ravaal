import {
  CallHandler,
  ExecutionContext,
  Injectable,
  LoggerService,
  NestInterceptor,
} from '@nestjs/common';
import { Request, Response } from 'express';
import { randomUUID } from 'node:crypto';
import { Observable, tap } from 'rxjs';

const REDACTED_KEYS =
  /phone|otp|token|authorization|cookie|title|body|note|message|content|order|url/i;

function safe(value: unknown): unknown {
  if (value instanceof Error) return { name: value.name };
  if (!value || typeof value !== 'object') return value;
  return Object.fromEntries(
    Object.entries(value as Record<string, unknown>).map(([key, item]) => [
      key,
      REDACTED_KEYS.test(key) ? '[REDACTED]' : safe(item),
    ]),
  );
}

@Injectable()
export class StructuredLogger implements LoggerService {
  private write(level: string, message: unknown, context?: string): void {
    const entry = JSON.stringify({
      timestamp: new Date().toISOString(),
      level,
      context,
      event: safe(message),
    });
    if (level === 'error') process.stderr.write(`${entry}\n`);
    else process.stdout.write(`${entry}\n`);
  }
  log(message: unknown, context?: string) {
    this.write('info', message, context);
  }
  error(message: unknown, _trace?: string, context?: string) {
    this.write('error', message, context);
  }
  warn(message: unknown, context?: string) {
    this.write('warn', message, context);
  }
  debug(message: unknown, context?: string) {
    this.write('debug', message, context);
  }
  verbose(message: unknown, context?: string) {
    this.write('trace', message, context);
  }
}

@Injectable()
export class RequestLoggingInterceptor implements NestInterceptor {
  constructor(private readonly logger: StructuredLogger) {}

  intercept(context: ExecutionContext, next: CallHandler): Observable<unknown> {
    const request = context
      .switchToHttp()
      .getRequest<Request & { traceId?: string }>();
    const response = context.switchToHttp().getResponse<Response>();
    request.traceId =
      request.headers['x-request-id']?.toString().slice(0, 64) || randomUUID();
    response.setHeader('x-request-id', request.traceId);
    const started = Date.now();
    return next.handle().pipe(
      tap({
        finalize: () =>
          this.logger.log({
            type: 'request',
            traceId: request.traceId,
            method: request.method,
            path: request.path,
            status: response.statusCode,
            durationMs: Date.now() - started,
          }),
      }),
    );
  }
}
