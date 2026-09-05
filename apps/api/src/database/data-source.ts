import 'dotenv/config';
import 'reflect-metadata';
import { DataSource } from 'typeorm';
import { loadEnvironment } from '../config/environment.js';
import { ENTITIES } from './entities.js';
import { InitialSchema1700000000000 } from './migrations/1700000000000-InitialSchema.js';
import { SecurityAndAdmin1700000001000 } from './migrations/1700000001000-SecurityAndAdmin.js';
import { AdminIdempotency1700000002000 } from './migrations/1700000002000-AdminIdempotency.js';

const env = loadEnvironment();

export default new DataSource({
  type: 'postgres',
  url: env.databaseUrl,
  entities: ENTITIES,
  migrations: [
    InitialSchema1700000000000,
    SecurityAndAdmin1700000001000,
    AdminIdempotency1700000002000,
  ],
  synchronize: false,
  ssl: env.databaseSsl ? { rejectUnauthorized: true } : false,
});
