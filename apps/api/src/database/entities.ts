import {
  Column,
  CreateDateColumn,
  Entity,
  Index,
  PrimaryColumn,
  PrimaryGeneratedColumn,
  UpdateDateColumn,
} from 'typeorm';

export type JsonObject = Record<string, unknown>;

@Entity('users')
export class UserEntity {
  @PrimaryColumn('uuid') id: string;
  @Index({ unique: true }) @Column({ name: 'phone_e164' }) phoneE164: string;
  @Column({ default: 'active' }) status: string;
  @Column({ name: 'delete_after', type: 'timestamptz', nullable: true })
  deleteAfter: Date | null;
  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
  @UpdateDateColumn({ name: 'updated_at', type: 'timestamptz' })
  updatedAt: Date;
}

@Entity('devices')
@Index(['userId', 'installationId'], { unique: true })
export class DeviceEntity {
  @PrimaryColumn('uuid') id: string;
  @Column({ name: 'user_id', type: 'uuid' }) userId: string;
  @Column({ name: 'installation_id' }) installationId: string;
  @Column() platform: string;
  @Column({ name: 'app_version' }) appVersion: string;
  @Column({ name: 'last_seen_at', type: 'timestamptz' }) lastSeenAt: Date;
  @Column({ name: 'revoked_at', type: 'timestamptz', nullable: true })
  revokedAt: Date | null;
  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
}

@Entity('sessions')
export class SessionEntity {
  @PrimaryColumn('uuid') id: string;
  @Index() @Column({ name: 'user_id', type: 'uuid' }) userId: string;
  @Column({ name: 'device_id', type: 'uuid' }) deviceId: string;
  @Index() @Column({ name: 'family_id', type: 'uuid' }) familyId: string;
  @Column({ name: 'token_hash' }) tokenHash: string;
  @Column({ name: 'previous_token_hash', nullable: true }) previousTokenHash:
    string | null;
  @Column({ name: 'reuse_detected_at', type: 'timestamptz', nullable: true })
  reuseDetectedAt: Date | null;
  @Column({ name: 'expires_at', type: 'timestamptz' }) expiresAt: Date;
  @Column({ name: 'revoked_at', type: 'timestamptz', nullable: true })
  revokedAt: Date | null;
  @Column({ name: 'last_used_at', type: 'timestamptz' }) lastUsedAt: Date;
  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
}

@Entity('refresh_token_history')
@Index(['sessionId', 'tokenHash'], { unique: true })
export class RefreshTokenHistoryEntity {
  @PrimaryColumn('uuid') id: string;
  @Column({ name: 'session_id', type: 'uuid' }) sessionId: string;
  @Index() @Column({ name: 'family_id', type: 'uuid' }) familyId: string;
  @Column({ name: 'token_hash' }) tokenHash: string;
  @Column({ name: 'rotated_at', type: 'timestamptz' }) rotatedAt: Date;
  @Column({ name: 'expires_at', type: 'timestamptz' }) expiresAt: Date;
}

@Entity('otp_challenges')
export class OtpChallengeEntity {
  @PrimaryColumn('uuid') id: string;
  @Column({ name: 'phone_hash' }) phoneHash: string;
  @Column({ name: 'device_hash' }) deviceHash: string;
  @Column({ default: 'requested' }) outcome: string;
  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
  @Column({ name: 'verified_at', type: 'timestamptz', nullable: true })
  verifiedAt: Date | null;
}

@Entity('account_requests')
@Index(['userId', 'type', 'idempotencyKey'], { unique: true })
export class AccountRequestEntity {
  @PrimaryColumn('uuid') id: string;
  @Column({ name: 'user_id', type: 'uuid' }) userId: string;
  @Column() type: 'export' | 'delete';
  @Column({ name: 'idempotency_key' }) idempotencyKey: string;
  @Column({ name: 'request_hash' }) requestHash: string;
  @Column({ nullable: true }) reason: string | null;
  @Column({ default: 'queued' }) state: string;
  @Column({ name: 'execute_after', type: 'timestamptz', nullable: true })
  executeAfter: Date | null;
  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
}

@Entity('export_jobs')
export class ExportJobEntity {
  @PrimaryColumn('uuid') id: string;
  @Index() @Column({ name: 'user_id', type: 'uuid' }) userId: string;
  @Column({ default: 'json' }) format: string;
  @Column({ default: 'queued' }) state: string;
  @Column({ name: 'storage_key', nullable: true }) storageKey: string | null;
  @Column({ name: 'failure_code', nullable: true }) failureCode: string | null;
  @Column({ name: 'expires_at', type: 'timestamptz', nullable: true })
  expiresAt: Date | null;
  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
}

@Entity('export_artifacts')
export class ExportArtifactEntity {
  @PrimaryColumn('uuid') id: string;
  @Index({ unique: true })
  @Column({ name: 'job_id', type: 'uuid' })
  jobId: string;
  @Column({ name: 'ciphertext', type: 'text' }) ciphertext: string;
  @Column() checksum: string;
  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
}

@Entity('purchases')
export class PurchaseEntity {
  @PrimaryColumn('uuid') id: string;
  @Column({ name: 'user_id', type: 'uuid' }) userId: string;
  @Column({ default: 'myket' }) provider: string;
  @Column({ name: 'product_id' }) productId: string;
  @Index({ unique: true }) @Column({ name: 'token_hmac' }) tokenHmac: string;
  @Index({ unique: true }) @Column({ name: 'order_hmac' }) orderHmac: string;
  @Column({ name: 'token_ciphertext', type: 'text' }) tokenCiphertext: string;
  @Column() state: string;
  @Column({ name: 'consumption_state', default: 'pending' })
  consumptionState: string;
  @Column({ name: 'verified_at', type: 'timestamptz' }) verifiedAt: Date;
  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
}

@Entity('entitlement_ledger')
export class EntitlementLedgerEntity {
  @PrimaryColumn('uuid') id: string;
  @Index() @Column({ name: 'user_id', type: 'uuid' }) userId: string;
  @Column({ name: 'product_id' }) productId: string;
  @Column() kind: 'grant' | 'revoke' | 'adjust';
  @Column({
    name: 'source_purchase_id',
    type: 'uuid',
    nullable: true,
    unique: true,
  })
  sourcePurchaseId: string | null;
  @Column({ name: 'starts_at', type: 'timestamptz' }) startsAt: Date;
  @Column({ name: 'ends_at', type: 'timestamptz' }) endsAt: Date;
  @Column() reason: string;
  @Column({ name: 'actor_id', type: 'uuid', nullable: true }) actorId:
    string | null;
  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
}

@Entity('entitlement_snapshots')
@Index(['userId', 'productId'], { unique: true })
export class EntitlementSnapshotEntity {
  @PrimaryColumn('uuid') id: string;
  @Column({ name: 'user_id', type: 'uuid' }) userId: string;
  @Column({ name: 'product_id' }) productId: string;
  @Column({ name: 'starts_at', type: 'timestamptz' }) startsAt: Date;
  @Column({ name: 'ends_at', type: 'timestamptz' }) endsAt: Date;
  @Column({ name: 'ledger_entry_id', type: 'uuid' }) ledgerEntryId: string;
  @UpdateDateColumn({ name: 'updated_at', type: 'timestamptz' })
  updatedAt: Date;
}

@Entity('sync_records')
@Index(['userId', 'entityType', 'entityId'], { unique: true })
export class SyncRecordEntity {
  @PrimaryColumn('uuid') id: string;
  @Column({ name: 'user_id', type: 'uuid' }) userId: string;
  @Column({ name: 'entity_type' }) entityType: string;
  @Column({ name: 'entity_id', type: 'uuid' }) entityId: string;
  @Column({ type: 'bigint', default: 1 }) revision: string;
  @Column({ type: 'jsonb', default: {} }) data: JsonObject;
  @Column({ name: 'field_versions', type: 'jsonb', default: {} })
  fieldVersions: JsonObject;
  @Column({ name: 'last_writer_device_id', type: 'uuid' })
  lastWriterDeviceId: string;
  @Column({ name: 'deleted_at', type: 'timestamptz', nullable: true })
  deletedAt: Date | null;
  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
  @UpdateDateColumn({ name: 'updated_at', type: 'timestamptz' })
  updatedAt: Date;
}

@Entity('sync_changes')
export class SyncChangeEntity {
  @PrimaryGeneratedColumn({ type: 'bigint' }) sequence: string;
  @Index() @Column({ name: 'user_id', type: 'uuid' }) userId: string;
  @Column({ name: 'entity_type' }) entityType: string;
  @Column({ name: 'entity_id', type: 'uuid' }) entityId: string;
  @Column({ type: 'bigint' }) revision: string;
  @Column() operation: string;
  @Column({ name: 'changed_fields', type: 'text', array: true })
  changedFields: string[];
  @Column({ type: 'jsonb', nullable: true }) data: JsonObject | null;
  @CreateDateColumn({ name: 'server_timestamp', type: 'timestamptz' })
  serverTimestamp: Date;
}

@Entity('conflicts')
export class ConflictEntity {
  @PrimaryColumn('uuid') id: string;
  @Column({ name: 'user_id', type: 'uuid' }) userId: string;
  @Column({ name: 'entity_type' }) entityType: string;
  @Column({ name: 'entity_id', type: 'uuid' }) entityId: string;
  @Column({ name: 'local_revision', type: 'bigint' }) localRevision: string;
  @Column({ name: 'remote_revision', type: 'bigint' }) remoteRevision: string;
  @Column({ name: 'local_payload', type: 'jsonb' }) localPayload: JsonObject;
  @Column({ name: 'remote_payload', type: 'jsonb' }) remotePayload: JsonObject;
  @Column({ type: 'text', array: true }) fields: string[];
  @Column({ default: 'open' }) state: string;
  @Column({ name: 'resolution', nullable: true }) resolution: string | null;
  @Column({ name: 'resolved_by_device_id', type: 'uuid', nullable: true })
  resolvedByDeviceId: string | null;
  @Column({ name: 'resolved_at', type: 'timestamptz', nullable: true })
  resolvedAt: Date | null;
  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
}

@Entity('idempotency_keys')
@Index(['scope', 'userId', 'key'], { unique: true })
export class IdempotencyKeyEntity {
  @PrimaryColumn('uuid') id: string;
  @Column() scope: string;
  @Column({ name: 'user_id', type: 'uuid' }) userId: string;
  @Column() key: string;
  @Column({ name: 'request_hash' }) requestHash: string;
  @Column({ default: 'completed' }) status: string;
  @Column({ type: 'jsonb' }) response: JsonObject;
  @Column({ name: 'expires_at', type: 'timestamptz' }) expiresAt: Date;
  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
}

@Entity('durable_jobs')
export class DurableJobEntity {
  @PrimaryColumn('uuid') id: string;
  @Column() type: string;
  @Column({ type: 'jsonb' }) payload: JsonObject;
  @Column({ default: 'queued' }) state: string;
  @Column({ default: 0 }) attempts: number;
  @Column({ name: 'next_attempt_at', type: 'timestamptz' }) nextAttemptAt: Date;
  @Column({ name: 'last_error_code', nullable: true }) lastErrorCode:
    string | null;
  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
  @UpdateDateColumn({ name: 'updated_at', type: 'timestamptz' })
  updatedAt: Date;
}

@Entity('admin_users')
export class AdminUserEntity {
  @PrimaryColumn('uuid') id: string;
  @Index({ unique: true }) @Column() subject: string;
  @Index({ unique: true }) @Column() email: string;
  @Column({ name: 'display_name' }) displayName: string;
  @Column({ name: 'password_hash' }) passwordHash: string;
  @Column({ name: 'mfa_secret_ciphertext', type: 'text' })
  mfaSecretCiphertext: string;
  @Column({ type: 'text', array: true }) roles: string[];
  @Column({ default: 'active' }) status: string;
  @Column({ name: 'mfa_verified', default: false }) mfaVerified: boolean;
  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
}

@Entity('admin_sessions')
export class AdminSessionEntity {
  @PrimaryColumn('uuid') id: string;
  @Index() @Column({ name: 'admin_id', type: 'uuid' }) adminId: string;
  @Column({ name: 'token_hash' }) tokenHash: string;
  @Column({ name: 'mfa_verified_at', type: 'timestamptz' }) mfaVerifiedAt: Date;
  @Column({ name: 'expires_at', type: 'timestamptz' }) expiresAt: Date;
  @Column({ name: 'last_seen_at', type: 'timestamptz' }) lastSeenAt: Date;
  @Column({ name: 'ip_hash' }) ipHash: string;
  @Column({ name: 'revoked_at', type: 'timestamptz', nullable: true })
  revokedAt: Date | null;
  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
}

@Entity('admin_idempotency_keys')
@Index(['actorId', 'route', 'key'], { unique: true })
export class AdminIdempotencyEntity {
  @PrimaryColumn('uuid') id: string;
  @Column({ name: 'actor_id', type: 'uuid' }) actorId: string;
  @Column() route: string;
  @Column() key: string;
  @Column({ name: 'request_hash' }) requestHash: string;
  @Column({ type: 'jsonb' }) response: JsonObject;
  @Column({ name: 'expires_at', type: 'timestamptz' }) expiresAt: Date;
  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
}

@Entity('audit_events')
export class AuditEventEntity {
  @PrimaryColumn('uuid') id: string;
  @Index() @Column({ name: 'actor_id', type: 'uuid' }) actorId: string;
  @Column() action: string;
  @Column({ name: 'target_type' }) targetType: string;
  @Column({ name: 'target_id' }) targetId: string;
  @Column() reason: string;
  @Column({ name: 'redacted_diff', type: 'jsonb', default: {} })
  redactedDiff: JsonObject;
  @Column({ name: 'ip_hash', nullable: true }) ipHash: string | null;
  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
}

@Entity('feature_flags')
@Index(['key', 'environment'], { unique: true })
export class FeatureFlagEntity {
  @PrimaryColumn('uuid') id: string;
  @Column() key: string;
  @Column() environment: string;
  @Column({ default: false }) enabled: boolean;
  @Column({ name: 'enabled_percentage', default: 0 }) enabledPercentage: number;
  @Column({ name: 'minimum_version', nullable: true }) minimumVersion:
    string | null;
  @Column({ name: 'maximum_version', nullable: true }) maximumVersion:
    string | null;
  @Column({ name: 'entitlement_required', nullable: true })
  entitlementRequired: string | null;
  @Column({ name: 'kill_switch', default: false }) killSwitch: boolean;
  @Column({ name: 'updated_by', type: 'uuid' }) updatedBy: string;
  @UpdateDateColumn({ name: 'updated_at', type: 'timestamptz' })
  updatedAt: Date;
}

@Entity('holiday_datasets')
export class HolidayDatasetEntity {
  @PrimaryColumn('uuid') id: string;
  @Index({ unique: true }) @Column() version: string;
  @Column() source: string;
  @Column() checksum: string;
  @Column({ name: 'effective_date', type: 'date' }) effectiveDate: string;
  @Column({ name: 'published_at', type: 'timestamptz', nullable: true })
  publishedAt: Date | null;
  @Column({ default: 'draft' }) status: string;
  @Column({ type: 'jsonb' }) holidays: JsonObject;
  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
}

@Entity('templates')
export class TemplateEntity {
  @PrimaryColumn('uuid') id: string;
  @Column() locale: string;
  @Column() category: string;
  @Column() version: number;
  @Column() title: string;
  @Column({ type: 'jsonb' }) definition: JsonObject;
  @Column({ name: 'medication_notice', nullable: true }) medicationNotice:
    string | null;
  @Column({ default: false }) premium: boolean;
  @Column({ default: false }) published: boolean;
  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
  @UpdateDateColumn({ name: 'updated_at', type: 'timestamptz' })
  updatedAt: Date;
}

@Entity('support_tickets')
export class SupportTicketEntity {
  @PrimaryColumn('uuid') id: string;
  @Index() @Column({ name: 'user_id', type: 'uuid' }) userId: string;
  @Column() category: string;
  @Column({ type: 'text' }) message: string;
  @Column({ default: 'open' }) status: string;
  @Column({ default: 'normal' }) priority: string;
  @Column({ name: 'assigned_admin_id', type: 'uuid', nullable: true })
  assignedAdminId: string | null;
  @Column({ name: 'diagnostic_bundle_ref', nullable: true })
  diagnosticBundleRef: string | null;
  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
  @UpdateDateColumn({ name: 'updated_at', type: 'timestamptz' })
  updatedAt: Date;
}

@Entity('minimum_versions')
@Index(['platform', 'channel'], { unique: true })
export class MinimumVersionEntity {
  @PrimaryColumn('uuid') id: string;
  @Column() platform: string;
  @Column() channel: string;
  @Column({ name: 'minimum_version' }) minimumVersion: string;
  @Column({ name: 'recommended_version' }) recommendedVersion: string;
  @Column({ name: 'force_after', type: 'timestamptz', nullable: true })
  forceAfter: Date | null;
  @Column({ name: 'updated_by', type: 'uuid' }) updatedBy: string;
  @UpdateDateColumn({ name: 'updated_at', type: 'timestamptz' })
  updatedAt: Date;
}

@Entity('campaigns')
export class CampaignEntity {
  @PrimaryColumn('uuid') id: string;
  @Column() name: string;
  @Column({ name: 'audience_rule', type: 'jsonb' }) audienceRule: JsonObject;
  @Column() title: string;
  @Column({ type: 'text' }) body: string;
  @Column({ name: 'consent_required' }) consentRequired: boolean;
  @Column({ name: 'scheduled_at', type: 'timestamptz' }) scheduledAt: Date;
  @Column({ default: 'draft' }) state: string;
  @Column({ name: 'created_by', type: 'uuid' }) createdBy: string;
  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
  @UpdateDateColumn({ name: 'updated_at', type: 'timestamptz' })
  updatedAt: Date;
}

export const ENTITIES = [
  UserEntity,
  DeviceEntity,
  SessionEntity,
  RefreshTokenHistoryEntity,
  OtpChallengeEntity,
  AccountRequestEntity,
  ExportJobEntity,
  ExportArtifactEntity,
  PurchaseEntity,
  EntitlementLedgerEntity,
  EntitlementSnapshotEntity,
  SyncRecordEntity,
  SyncChangeEntity,
  ConflictEntity,
  IdempotencyKeyEntity,
  DurableJobEntity,
  AdminUserEntity,
  AdminSessionEntity,
  AdminIdempotencyEntity,
  AuditEventEntity,
  FeatureFlagEntity,
  HolidayDatasetEntity,
  TemplateEntity,
  SupportTicketEntity,
  MinimumVersionEntity,
  CampaignEntity,
];
