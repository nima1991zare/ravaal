import { MigrationInterface, QueryRunner } from 'typeorm';

export class SecurityAndAdmin1700000001000 implements MigrationInterface {
  name = 'SecurityAndAdmin1700000001000';

  async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      CREATE TABLE refresh_token_history (
        id uuid PRIMARY KEY, session_id uuid NOT NULL REFERENCES sessions(id) ON DELETE CASCADE,
        family_id uuid NOT NULL, token_hash varchar NOT NULL, rotated_at timestamptz NOT NULL,
        expires_at timestamptz NOT NULL, UNIQUE(session_id, token_hash)
      );
      CREATE INDEX idx_refresh_history_family ON refresh_token_history(family_id);
      CREATE TABLE export_artifacts (
        id uuid PRIMARY KEY, job_id uuid NOT NULL UNIQUE REFERENCES export_jobs(id) ON DELETE CASCADE,
        ciphertext text NOT NULL, checksum varchar NOT NULL, created_at timestamptz NOT NULL DEFAULT now()
      );
      UPDATE purchases SET order_hmac = 'legacy:' || id::text WHERE order_hmac IS NULL;
      ALTER TABLE purchases ALTER COLUMN order_hmac SET NOT NULL;
      CREATE UNIQUE INDEX uq_purchases_order_hmac ON purchases(order_hmac);
      ALTER TABLE conflicts ADD COLUMN resolution varchar, ADD COLUMN resolved_by_device_id uuid REFERENCES devices(id), ADD COLUMN resolved_at timestamptz;
      ALTER TABLE admin_users ADD COLUMN email varchar, ADD COLUMN display_name varchar,
        ADD COLUMN password_hash varchar, ADD COLUMN mfa_secret_ciphertext text;
      UPDATE admin_users SET email = subject, display_name = subject, password_hash = 'disabled', mfa_secret_ciphertext = 'disabled';
      ALTER TABLE admin_users ALTER COLUMN email SET NOT NULL, ALTER COLUMN display_name SET NOT NULL,
        ALTER COLUMN password_hash SET NOT NULL, ALTER COLUMN mfa_secret_ciphertext SET NOT NULL;
      CREATE UNIQUE INDEX uq_admin_users_email ON admin_users(email);
      CREATE TABLE admin_sessions (
        id uuid PRIMARY KEY, admin_id uuid NOT NULL REFERENCES admin_users(id), token_hash varchar NOT NULL,
        mfa_verified_at timestamptz NOT NULL, expires_at timestamptz NOT NULL, last_seen_at timestamptz NOT NULL,
        ip_hash varchar NOT NULL, revoked_at timestamptz, created_at timestamptz NOT NULL DEFAULT now()
      );
      CREATE INDEX idx_admin_sessions_admin ON admin_sessions(admin_id);
      ALTER TABLE support_tickets ADD COLUMN priority varchar NOT NULL DEFAULT 'normal';
      CREATE TABLE minimum_versions (
        id uuid PRIMARY KEY, platform varchar NOT NULL, channel varchar NOT NULL, minimum_version varchar NOT NULL,
        recommended_version varchar NOT NULL, force_after timestamptz, updated_by uuid NOT NULL REFERENCES admin_users(id),
        updated_at timestamptz NOT NULL DEFAULT now(), UNIQUE(platform, channel)
      );
      CREATE TABLE campaigns (
        id uuid PRIMARY KEY, name varchar NOT NULL, audience_rule jsonb NOT NULL, title varchar NOT NULL, body text NOT NULL,
        consent_required boolean NOT NULL, scheduled_at timestamptz NOT NULL, state varchar NOT NULL DEFAULT 'draft',
        created_by uuid NOT NULL REFERENCES admin_users(id), created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now()
      );
    `);
  }

  async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      DROP TABLE campaigns, minimum_versions, admin_sessions, export_artifacts, refresh_token_history;
      ALTER TABLE support_tickets DROP COLUMN priority;
      ALTER TABLE conflicts DROP COLUMN resolution, DROP COLUMN resolved_by_device_id, DROP COLUMN resolved_at;
      DROP INDEX uq_purchases_order_hmac; ALTER TABLE purchases ALTER COLUMN order_hmac DROP NOT NULL;
      DROP INDEX uq_admin_users_email;
      ALTER TABLE admin_users DROP COLUMN email, DROP COLUMN display_name, DROP COLUMN password_hash, DROP COLUMN mfa_secret_ciphertext;
    `);
  }
}
