import { INestApplication, ValidationPipe } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { DocumentBuilder, SwaggerModule } from '@nestjs/swagger';
import helmet from 'helmet';
import { AppModule } from './app.module.js';
import { StructuredLogger } from './common/logging.js';
import { ENVIRONMENT, Environment } from './config/environment.js';

export function configureApplication(
  app: INestApplication,
  env: Environment,
): void {
  app.getHttpAdapter().getInstance().set('trust proxy', env.trustedProxyHops);
  app.use(
    helmet({ contentSecurityPolicy: env.swaggerEnabled ? false : undefined }),
  );
  app.enableCors({
    credentials: true,
    methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE'],
    allowedHeaders: [
      'authorization',
      'content-type',
      'idempotency-key',
      'x-request-id',
    ],
    origin: (
      origin: string | undefined,
      callback: (error: Error | null, allow?: boolean) => void,
    ) => callback(null, !origin || env.corsOrigins.includes(origin)),
  });
  app.useGlobalPipes(
    new ValidationPipe({
      transform: true,
      whitelist: true,
      forbidNonWhitelisted: true,
      stopAtFirstError: false,
    }),
  );
  app.enableShutdownHooks();
  if (env.swaggerEnabled) {
    const document = SwaggerModule.createDocument(
      app,
      new DocumentBuilder()
        .setTitle('Ravaal API')
        .setVersion('1.0')
        .addBearerAuth()
        .build(),
    );
    SwaggerModule.setup('docs', app, document, {
      jsonDocumentUrl: 'openapi.json',
    });
  }
}

async function bootstrap() {
  const app = await NestFactory.create(AppModule, { bufferLogs: true });
  const env = app.get<Environment>(ENVIRONMENT);
  app.useLogger(app.get(StructuredLogger));
  configureApplication(app, env);
  await app.listen(env.port, '0.0.0.0');
}
await bootstrap();
