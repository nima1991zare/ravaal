import { MigrationInterface, QueryRunner } from 'typeorm';

export class AdminIdempotency1700000002000 implements MigrationInterface {
  name = 'AdminIdempotency1700000002000';

  async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      CREATE TABLE admin_idempotency_keys (
        id uuid PRIMARY KEY,
        actor_id uuid NOT NULL REFERENCES admin_users(id),
        route varchar NOT NULL,
        key varchar NOT NULL,
        request_hash varchar NOT NULL,
        response jsonb NOT NULL,
        expires_at timestamptz NOT NULL,
        created_at timestamptz NOT NULL DEFAULT now(),
        UNIQUE(actor_id, route, key)
      );
      CREATE INDEX idx_admin_idempotency_expiry ON admin_idempotency_keys(expires_at);
    `);
  }

  async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query('DROP TABLE admin_idempotency_keys');
  }
}
