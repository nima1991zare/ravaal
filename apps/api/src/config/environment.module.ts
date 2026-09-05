import { Global, Module } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';
import { ENVIRONMENT, loadEnvironment } from './environment.js';

@Global()
@Module({
  imports: [ConfigModule.forRoot({ isGlobal: true })],
  providers: [{ provide: ENVIRONMENT, useFactory: loadEnvironment }],
  exports: [ENVIRONMENT],
})
export class EnvironmentModule {}
