import { randomUUID } from 'node:crypto';
import { hash } from 'argon2';
import { encrypt } from '../common/crypto.js';
import { loadEnvironment } from '../config/environment.js';
import dataSource from './data-source.js';
import { AdminUserEntity } from './entities.js';

if (process.env.NODE_ENV !== 'development')
  throw new Error('Seed is development-only');
const email = process.env.SEED_ADMIN_EMAIL?.trim().toLowerCase();
const password = process.env.SEED_ADMIN_PASSWORD;
const totpSecret = process.env.SEED_ADMIN_TOTP_SECRET?.trim();
if (!email || !password || password.length < 12 || !totpSecret)
  throw new Error(
    'Explicit development admin email, strong password, and TOTP secret are required',
  );
const env = loadEnvironment();

await dataSource.initialize();
const repository = dataSource.getRepository(AdminUserEntity);
if (!(await repository.findOneBy({ email }))) {
  await repository.save(
    repository.create({
      id: randomUUID(),
      subject: email,
      email,
      displayName: 'Development owner',
      passwordHash: await hash(password),
      mfaSecretCiphertext: encrypt(totpSecret, env.adminMfaEncryptionKey),
      roles: ['owner'],
      status: 'active',
      mfaVerified: true,
    }),
  );
}
await dataSource.destroy();
