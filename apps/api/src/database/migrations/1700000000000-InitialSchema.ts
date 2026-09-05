import { MigrationInterface, QueryRunner } from 'typeorm';

export class InitialSchema1700000000000 implements MigrationInterface {
  name = 'InitialSchema1700000000000';

  async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      CREATE TABLE users (
        id uuid PRIMARY KEY, phone_e164 varchar NOT NULL UNIQUE, status varchar NOT NULL DEFAULT 'active',
        delete_after timestamptz, created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now()
      );
      CREATE TABLE devices (
        id uuid PRIMARY KEY, user_id uuid NOT NULL REFERENCES users(id), installation_id varchar NOT NULL,
        platform varchar NOT NULL, app_version varchar NOT NULL, last_seen_at timestamptz NOT NULL, revoked_at timestamptz,
        created_at timestamptz NOT NULL DEFAULT now(), UNIQUE(user_id, installation_id)
      );
      CREATE TABLE sessions (
        id uuid PRIMARY KEY, user_id uuid NOT NULL REFERENCES users(id), device_id uuid NOT NULL REFERENCES devices(id), family_id uuid NOT NULL,
        token_hash varchar NOT NULL, previous_token_hash varchar, reuse_detected_at timestamptz, expires_at timestamptz NOT NULL,
        revoked_at timestamptz, last_used_at timestamptz NOT NULL, created_at timestamptz NOT NULL DEFAULT now()
      );
      CREATE INDEX idx_sessions_user ON sessions(user_id); CREATE INDEX idx_sessions_family ON sessions(family_id);
      CREATE TABLE otp_challenges (
        id uuid PRIMARY KEY, phone_hash varchar NOT NULL, device_hash varchar NOT NULL, outcome varchar NOT NULL DEFAULT 'requested',
        created_at timestamptz NOT NULL DEFAULT now(), verified_at timestamptz
      );
      CREATE TABLE account_requests (
        id uuid PRIMARY KEY, user_id uuid NOT NULL REFERENCES users(id), type varchar NOT NULL CHECK(type IN ('export','delete')),
        idempotency_key varchar NOT NULL, request_hash varchar NOT NULL, reason varchar, state varchar NOT NULL DEFAULT 'queued', execute_after timestamptz,
        created_at timestamptz NOT NULL DEFAULT now(), UNIQUE(user_id,type,idempotency_key)
      );
      CREATE TABLE export_jobs (
        id uuid PRIMARY KEY, user_id uuid NOT NULL REFERENCES users(id), format varchar NOT NULL DEFAULT 'json', state varchar NOT NULL DEFAULT 'queued',
        storage_key varchar, failure_code varchar, expires_at timestamptz, created_at timestamptz NOT NULL DEFAULT now()
      );
      CREATE INDEX idx_export_jobs_user ON export_jobs(user_id);
      CREATE TABLE purchases (
        id uuid PRIMARY KEY, user_id uuid NOT NULL REFERENCES users(id), provider varchar NOT NULL DEFAULT 'myket', product_id varchar NOT NULL,
        token_hmac varchar NOT NULL UNIQUE, order_hmac varchar, token_ciphertext text NOT NULL, state varchar NOT NULL,
        consumption_state varchar NOT NULL DEFAULT 'pending', verified_at timestamptz NOT NULL, created_at timestamptz NOT NULL DEFAULT now()
      );
      CREATE TABLE entitlement_ledger (
        id uuid PRIMARY KEY, user_id uuid NOT NULL REFERENCES users(id), product_id varchar NOT NULL,
        kind varchar NOT NULL CHECK(kind IN ('grant','revoke','adjust')), source_purchase_id uuid UNIQUE REFERENCES purchases(id),
        starts_at timestamptz NOT NULL, ends_at timestamptz NOT NULL, reason varchar NOT NULL, actor_id uuid,
        created_at timestamptz NOT NULL DEFAULT now()
      );
      CREATE INDEX idx_entitlement_ledger_user_product ON entitlement_ledger(user_id,product_id,created_at);
      CREATE TABLE entitlement_snapshots (
        id uuid PRIMARY KEY, user_id uuid NOT NULL REFERENCES users(id), product_id varchar NOT NULL, starts_at timestamptz NOT NULL,
        ends_at timestamptz NOT NULL, ledger_entry_id uuid NOT NULL REFERENCES entitlement_ledger(id), updated_at timestamptz NOT NULL DEFAULT now(),
        UNIQUE(user_id,product_id)
      );
      CREATE TABLE sync_records (
        id uuid PRIMARY KEY, user_id uuid NOT NULL REFERENCES users(id), entity_type varchar NOT NULL, entity_id uuid NOT NULL,
        revision bigint NOT NULL DEFAULT 1, data jsonb NOT NULL DEFAULT '{}', field_versions jsonb NOT NULL DEFAULT '{}',
        last_writer_device_id uuid NOT NULL REFERENCES devices(id), deleted_at timestamptz,
        created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now(), UNIQUE(user_id,entity_type,entity_id)
      );
      CREATE TABLE sync_changes (
        sequence bigserial PRIMARY KEY, user_id uuid NOT NULL REFERENCES users(id), entity_type varchar NOT NULL, entity_id uuid NOT NULL,
        revision bigint NOT NULL, operation varchar NOT NULL, changed_fields text[] NOT NULL, data jsonb,
        server_timestamp timestamptz NOT NULL DEFAULT now()
      );
      CREATE INDEX idx_sync_changes_user_sequence ON sync_changes(user_id,sequence);
      CREATE TABLE conflicts (
        id uuid PRIMARY KEY, user_id uuid NOT NULL REFERENCES users(id), entity_type varchar NOT NULL, entity_id uuid NOT NULL,
        local_revision bigint NOT NULL, remote_revision bigint NOT NULL, local_payload jsonb NOT NULL, remote_payload jsonb NOT NULL,
        fields text[] NOT NULL, state varchar NOT NULL DEFAULT 'open', created_at timestamptz NOT NULL DEFAULT now()
      );
      CREATE TABLE idempotency_keys (
        id uuid PRIMARY KEY, scope varchar NOT NULL, user_id uuid NOT NULL REFERENCES users(id), key varchar NOT NULL,
        request_hash varchar NOT NULL, status varchar NOT NULL DEFAULT 'completed', response jsonb NOT NULL,
        expires_at timestamptz NOT NULL, created_at timestamptz NOT NULL DEFAULT now(), UNIQUE(scope,user_id,key)
      );
      CREATE TABLE durable_jobs (
        id uuid PRIMARY KEY, type varchar NOT NULL, payload jsonb NOT NULL, state varchar NOT NULL DEFAULT 'queued', attempts int NOT NULL DEFAULT 0,
        next_attempt_at timestamptz NOT NULL, last_error_code varchar, created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now()
      );
      CREATE TABLE admin_users (
        id uuid PRIMARY KEY, subject varchar NOT NULL UNIQUE, roles text[] NOT NULL, status varchar NOT NULL DEFAULT 'active',
        mfa_verified boolean NOT NULL DEFAULT false, created_at timestamptz NOT NULL DEFAULT now()
      );
      CREATE TABLE audit_events (
        id uuid PRIMARY KEY, actor_id uuid NOT NULL REFERENCES admin_users(id), action varchar NOT NULL, target_type varchar NOT NULL,
        target_id varchar NOT NULL, reason varchar NOT NULL, redacted_diff jsonb NOT NULL DEFAULT '{}', ip_hash varchar,
        created_at timestamptz NOT NULL DEFAULT now()
      );
      CREATE INDEX idx_audit_actor_time ON audit_events(actor_id,created_at);
      CREATE TABLE feature_flags (
        id uuid PRIMARY KEY, key varchar NOT NULL, environment varchar NOT NULL, enabled boolean NOT NULL DEFAULT false,
        enabled_percentage int NOT NULL DEFAULT 0 CHECK(enabled_percentage BETWEEN 0 AND 100), minimum_version varchar, maximum_version varchar,
        entitlement_required varchar, kill_switch boolean NOT NULL DEFAULT false, updated_by uuid NOT NULL REFERENCES admin_users(id),
        updated_at timestamptz NOT NULL DEFAULT now(), UNIQUE(key,environment)
      );
      CREATE TABLE holiday_datasets (
        id uuid PRIMARY KEY, version varchar NOT NULL UNIQUE, source varchar NOT NULL, checksum varchar NOT NULL, effective_date date NOT NULL,
        published_at timestamptz, status varchar NOT NULL DEFAULT 'draft', holidays jsonb NOT NULL, created_at timestamptz NOT NULL DEFAULT now()
      );
      CREATE TABLE templates (
        id uuid PRIMARY KEY, locale varchar NOT NULL, category varchar NOT NULL, version int NOT NULL, title varchar NOT NULL,
        definition jsonb NOT NULL, medication_notice varchar, premium boolean NOT NULL DEFAULT false, published boolean NOT NULL DEFAULT false,
        created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now()
      );
      CREATE TABLE support_tickets (
        id uuid PRIMARY KEY, user_id uuid NOT NULL REFERENCES users(id), category varchar NOT NULL, message text NOT NULL,
        status varchar NOT NULL DEFAULT 'open', assigned_admin_id uuid REFERENCES admin_users(id), diagnostic_bundle_ref varchar,
        created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now()
      );
      CREATE INDEX idx_support_tickets_user ON support_tickets(user_id);

      CREATE FUNCTION reject_immutable_change() RETURNS trigger AS $$
      BEGIN RAISE EXCEPTION 'append-only table'; END; $$ LANGUAGE plpgsql;
      CREATE TRIGGER entitlement_ledger_immutable BEFORE UPDATE OR DELETE ON entitlement_ledger FOR EACH ROW EXECUTE FUNCTION reject_immutable_change();
      CREATE TRIGGER audit_events_immutable BEFORE UPDATE OR DELETE ON audit_events FOR EACH ROW EXECUTE FUNCTION reject_immutable_change();
    `);
  }

  async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      DROP TABLE IF EXISTS support_tickets, templates, holiday_datasets, feature_flags, audit_events, admin_users,
      durable_jobs, idempotency_keys, conflicts, sync_changes, sync_records, entitlement_snapshots,
      entitlement_ledger, purchases, export_jobs, account_requests, otp_challenges, sessions, devices, users CASCADE;
      DROP FUNCTION IF EXISTS reject_immutable_change();
    `);
  }
}
