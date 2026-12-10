CREATE TABLE IF NOT EXISTS schema_migrations (
  migration_key TEXT PRIMARY KEY,
  checksum TEXT NOT NULL,
  applied_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS clients (
  client_id TEXT PRIMARY KEY,
  display_name TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE','PAUSED','DISABLED')),
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  updated_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS client_api_keys (
  api_key_id TEXT PRIMARY KEY,
  client_id TEXT NOT NULL REFERENCES clients(client_id) ON DELETE CASCADE,
  label TEXT NOT NULL,
  key_prefix TEXT NOT NULL,
  key_hash TEXT NOT NULL UNIQUE,
  pepper_version TEXT NOT NULL,
  scopes_json TEXT NOT NULL DEFAULT '[]',
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  expires_at TEXT,
  last_used_at TEXT,
  revoked_at TEXT
);
CREATE INDEX IF NOT EXISTS idx_client_api_keys_client ON client_api_keys(client_id, revoked_at);

CREATE TABLE IF NOT EXISTS providers (
  provider_id TEXT PRIMARY KEY,
  display_name TEXT NOT NULL,
  provider_type TEXT NOT NULL CHECK (provider_type IN ('MODEL_PROVIDER','API_SERVICE_PROVIDER','CLOUD_PROVIDER')),
  adapter_key TEXT NOT NULL,
  official_docs_url TEXT,
  discovery_method TEXT NOT NULL DEFAULT 'UNSUPPORTED' CHECK (discovery_method IN ('ACCOUNT_API','OFFICIAL_CATALOGUE','MANUAL','UNSUPPORTED')),
  status TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE','PAUSED','DISABLED')),
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  updated_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS provider_accounts (
  provider_account_id TEXT PRIMARY KEY,
  provider_id TEXT NOT NULL REFERENCES providers(provider_id),
  label TEXT NOT NULL,
  external_account_ref TEXT,
  project_ref TEXT,
  organization_ref TEXT,
  region TEXT,
  priority INTEGER NOT NULL DEFAULT 100 CHECK (priority BETWEEN 1 AND 10000),
  status TEXT NOT NULL DEFAULT 'UNVERIFIED' CHECK (status IN ('UNVERIFIED','VERIFIED','DEGRADED','AUTH_FAILED','PAUSED','DISABLED')),
  last_tested_at TEXT,
  last_discovery_at TEXT,
  last_error_code TEXT,
  config_json TEXT NOT NULL DEFAULT '{}',
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  updated_at TEXT NOT NULL DEFAULT (datetime('now')),
  UNIQUE(provider_id, external_account_ref, project_ref, organization_ref)
);
CREATE INDEX IF NOT EXISTS idx_provider_accounts_provider ON provider_accounts(provider_id, status, priority);

CREATE TABLE IF NOT EXISTS credentials (
  credential_id TEXT PRIMARY KEY,
  provider_account_id TEXT NOT NULL REFERENCES provider_accounts(provider_account_id) ON DELETE CASCADE,
  label TEXT NOT NULL,
  secret_backend TEXT NOT NULL CHECK (secret_backend IN ('D1_ENVELOPE','AI_GATEWAY_BYOK')),
  secret_ref TEXT,
  gateway_id TEXT,
  gateway_provider_slug TEXT,
  gateway_key_alias TEXT,
  status TEXT NOT NULL DEFAULT 'PENDING_TEST' CHECK (status IN ('PENDING_TEST','AVAILABLE','LIMITED','AUTH_FAILED','PAUSED','DISABLED','ROTATION_REQUIRED')),
  priority INTEGER NOT NULL DEFAULT 100 CHECK (priority BETWEEN 1 AND 10000),
  last_tested_at TEXT,
  last_error_code TEXT,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  updated_at TEXT NOT NULL DEFAULT (datetime('now')),
  UNIQUE(provider_account_id, label),
  CHECK (
    (secret_backend = 'D1_ENVELOPE' AND secret_ref IS NOT NULL AND gateway_id IS NULL AND gateway_provider_slug IS NULL AND gateway_key_alias IS NULL)
    OR
    (secret_backend = 'AI_GATEWAY_BYOK' AND secret_ref IS NULL AND gateway_id IS NOT NULL AND gateway_provider_slug IS NOT NULL AND gateway_key_alias IS NOT NULL)
  )
);
CREATE INDEX IF NOT EXISTS idx_credentials_account ON credentials(provider_account_id, status, priority);

CREATE TABLE IF NOT EXISTS encryption_key_versions (
  key_version TEXT PRIMARY KEY,
  algorithm TEXT NOT NULL DEFAULT 'AES-GCM-256' CHECK (algorithm='AES-GCM-256'),
  status TEXT NOT NULL CHECK (status IN ('ACTIVE','DECRYPT_ONLY','RETIRED')),
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  activated_at TEXT,
  retired_at TEXT
);

CREATE TABLE IF NOT EXISTS credential_secrets (
  credential_id TEXT PRIMARY KEY REFERENCES credentials(credential_id) ON DELETE CASCADE,
  key_version TEXT NOT NULL REFERENCES encryption_key_versions(key_version),
  nonce TEXT NOT NULL,
  ciphertext TEXT NOT NULL,
  updated_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS models (
  model_id TEXT PRIMARY KEY,
  provider_account_id TEXT NOT NULL REFERENCES provider_accounts(provider_account_id) ON DELETE CASCADE,
  provider_model_ref TEXT NOT NULL,
  display_name TEXT NOT NULL,
  model_family TEXT NOT NULL CHECK (model_family IN ('TEXT','VISION','AUDIO_INPUT','AUDIO_OUTPUT','IMAGE_GENERATION','VIDEO_GENERATION','EMBEDDING','RERANKING','MULTIMODAL','OTHER')),
  api_protocol TEXT NOT NULL,
  endpoint_path TEXT,
  capabilities_json TEXT NOT NULL DEFAULT '[]',
  input_modalities_json TEXT NOT NULL DEFAULT '[]',
  output_modalities_json TEXT NOT NULL DEFAULT '[]',
  metadata_json TEXT NOT NULL DEFAULT '{}',
  catalogue_origin TEXT NOT NULL CHECK (catalogue_origin IN ('ACCOUNT_DISCOVERY','OFFICIAL_CATALOGUE','MANUAL')),
  metadata_provenance TEXT NOT NULL DEFAULT 'UNKNOWN' CHECK (metadata_provenance IN ('OFFICIAL_API','OFFICIAL_DOCS','MANUAL','UNKNOWN')),
  operator_state TEXT NOT NULL DEFAULT 'DISABLED' CHECK (operator_state IN ('DISABLED','ENABLED','PAUSED')),
  test_status TEXT NOT NULL DEFAULT 'NOT_TESTED' CHECK (test_status IN ('NOT_TESTED','PASSED','FAILED')),
  availability TEXT NOT NULL DEFAULT 'UNKNOWN' CHECK (availability IN ('UNKNOWN','AVAILABLE','DEGRADED','UNAVAILABLE','MISSING','STALE')),
  priority INTEGER NOT NULL DEFAULT 100 CHECK (priority BETWEEN 1 AND 10000),
  last_discovered_at TEXT,
  last_tested_at TEXT,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  updated_at TEXT NOT NULL DEFAULT (datetime('now')),
  UNIQUE(provider_account_id, provider_model_ref)
);
CREATE INDEX IF NOT EXISTS idx_models_selectable ON models(operator_state, test_status, availability, priority);
CREATE INDEX IF NOT EXISTS idx_models_account ON models(provider_account_id, catalogue_origin);

CREATE TABLE IF NOT EXISTS api_services (
  api_service_id TEXT PRIMARY KEY,
  provider_account_id TEXT NOT NULL REFERENCES provider_accounts(provider_account_id) ON DELETE CASCADE,
  provider_service_ref TEXT NOT NULL,
  display_name TEXT NOT NULL,
  service_category TEXT NOT NULL CHECK (service_category IN ('SEARCH','EXTRACTION','IMAGE','VIDEO','AUDIO','COMPUTE','REST_API','OTHER')),
  base_url TEXT NOT NULL,
  api_protocol TEXT NOT NULL,
  operations_json TEXT NOT NULL DEFAULT '[]',
  capabilities_json TEXT NOT NULL DEFAULT '[]',
  openapi_document_ref TEXT,
  metadata_json TEXT NOT NULL DEFAULT '{}',
  catalogue_origin TEXT NOT NULL CHECK (catalogue_origin IN ('ACCOUNT_DISCOVERY','OFFICIAL_CATALOGUE','MANUAL')),
  metadata_provenance TEXT NOT NULL DEFAULT 'UNKNOWN' CHECK (metadata_provenance IN ('OFFICIAL_API','OFFICIAL_DOCS','MANUAL','UNKNOWN')),
  operator_state TEXT NOT NULL DEFAULT 'DISABLED' CHECK (operator_state IN ('DISABLED','ENABLED','PAUSED')),
  test_status TEXT NOT NULL DEFAULT 'NOT_TESTED' CHECK (test_status IN ('NOT_TESTED','PASSED','FAILED')),
  availability TEXT NOT NULL DEFAULT 'UNKNOWN' CHECK (availability IN ('UNKNOWN','AVAILABLE','DEGRADED','UNAVAILABLE','MISSING','STALE')),
  priority INTEGER NOT NULL DEFAULT 100 CHECK (priority BETWEEN 1 AND 10000),
  last_discovered_at TEXT,
  last_tested_at TEXT,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  updated_at TEXT NOT NULL DEFAULT (datetime('now')),
  UNIQUE(provider_account_id, provider_service_ref)
);
CREATE INDEX IF NOT EXISTS idx_api_services_selectable ON api_services(operator_state, test_status, availability, priority);

CREATE TABLE IF NOT EXISTS discovery_runs (
  discovery_run_id TEXT PRIMARY KEY,
  provider_account_id TEXT NOT NULL REFERENCES provider_accounts(provider_account_id),
  status TEXT NOT NULL CHECK (status IN ('RUNNING','SUCCEEDED','PARTIAL','FAILED')),
  started_at TEXT NOT NULL DEFAULT (datetime('now')),
  finished_at TEXT,
  result_count INTEGER NOT NULL DEFAULT 0,
  error_class TEXT,
  error_code TEXT,
  error_message_safe TEXT,
  snapshot_hash TEXT
);
CREATE INDEX IF NOT EXISTS idx_discovery_runs_account ON discovery_runs(provider_account_id, started_at DESC);

CREATE TABLE IF NOT EXISTS discovery_snapshot_items (
  snapshot_item_id TEXT PRIMARY KEY,
  discovery_run_id TEXT NOT NULL REFERENCES discovery_runs(discovery_run_id) ON DELETE CASCADE,
  resource_kind TEXT NOT NULL CHECK (resource_kind IN ('MODEL','API_SERVICE')),
  provider_resource_ref TEXT NOT NULL,
  change_kind TEXT NOT NULL CHECK (change_kind IN ('NEW','CHANGED','UNCHANGED','MISSING')),
  metadata_hash TEXT NOT NULL,
  metadata_json TEXT NOT NULL,
  observed_at TEXT NOT NULL DEFAULT (datetime('now')),
  UNIQUE(discovery_run_id, resource_kind, provider_resource_ref)
);

CREATE TABLE IF NOT EXISTS resource_aliases (
  alias_id TEXT PRIMARY KEY,
  alias_scope TEXT NOT NULL DEFAULT 'GLOBAL' CHECK (alias_scope IN ('GLOBAL','CLIENT')),
  client_id TEXT REFERENCES clients(client_id) ON DELETE CASCADE,
  resource_kind TEXT NOT NULL CHECK (resource_kind IN ('MODEL','API_SERVICE')),
  resource_id TEXT NOT NULL,
  alias TEXT NOT NULL,
  priority INTEGER NOT NULL DEFAULT 100,
  enabled INTEGER NOT NULL DEFAULT 1 CHECK (enabled IN (0,1)),
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  CHECK ((alias_scope='GLOBAL' AND client_id IS NULL) OR (alias_scope='CLIENT' AND client_id IS NOT NULL))
);
CREATE INDEX IF NOT EXISTS idx_resource_aliases_lookup ON resource_aliases(alias_scope, client_id, alias, enabled);

CREATE TABLE IF NOT EXISTS routing_policies (
  routing_policy_id TEXT PRIMARY KEY,
  client_id TEXT REFERENCES clients(client_id) ON DELETE CASCADE,
  task_alias TEXT NOT NULL,
  service_category TEXT NOT NULL CHECK (service_category IN ('MODEL_INFERENCE','EMBEDDING','RERANKING','SEARCH','EXTRACTION','IMAGE','VIDEO','AUDIO','COMPUTE','REST_API','OTHER')),
  execution_mode TEXT NOT NULL DEFAULT 'SMART' CHECK (execution_mode IN ('SMART','MANUAL')),
  execution_authority TEXT NOT NULL DEFAULT 'SMART_API_NATIVE' CHECK (execution_authority IN ('SMART_API_NATIVE','AI_GATEWAY')),
  policy_json TEXT NOT NULL DEFAULT '{}',
  enabled INTEGER NOT NULL DEFAULT 1 CHECK (enabled IN (0,1)),
  updated_at TEXT NOT NULL DEFAULT (datetime('now'))
);
CREATE UNIQUE INDEX IF NOT EXISTS idx_routing_policies_global_unique
  ON routing_policies(task_alias, service_category) WHERE client_id IS NULL;
CREATE UNIQUE INDEX IF NOT EXISTS idx_routing_policies_client_unique
  ON routing_policies(client_id, task_alias, service_category) WHERE client_id IS NOT NULL;

CREATE TABLE IF NOT EXISTS budget_policies (
  budget_policy_id TEXT PRIMARY KEY,
  client_id TEXT NOT NULL REFERENCES clients(client_id) ON DELETE CASCADE,
  label TEXT NOT NULL,
  currency TEXT NOT NULL DEFAULT 'USD' CHECK (currency='USD'),
  budget_limit_microusd INTEGER NOT NULL CHECK (budget_limit_microusd > 0),
  max_operation_cost_microusd INTEGER NOT NULL CHECK (max_operation_cost_microusd > 0 AND max_operation_cost_microusd <= budget_limit_microusd),
  window_kind TEXT NOT NULL CHECK (window_kind IN ('DAILY','WEEKLY','MONTHLY','LIFETIME')),
  timezone TEXT NOT NULL DEFAULT 'UTC',
  enabled INTEGER NOT NULL DEFAULT 1 CHECK (enabled IN (0,1)),
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  updated_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS budget_windows (
  budget_window_id TEXT PRIMARY KEY,
  budget_policy_id TEXT NOT NULL REFERENCES budget_policies(budget_policy_id) ON DELETE CASCADE,
  window_start TEXT NOT NULL,
  window_end TEXT NOT NULL,
  reserved_microusd INTEGER NOT NULL DEFAULT 0 CHECK (reserved_microusd >= 0),
  committed_microusd INTEGER NOT NULL DEFAULT 0 CHECK (committed_microusd >= 0),
  UNIQUE(budget_policy_id, window_start, window_end)
);

CREATE TABLE IF NOT EXISTS quota_policies (
  quota_policy_id TEXT PRIMARY KEY,
  provider_account_id TEXT NOT NULL REFERENCES provider_accounts(provider_account_id) ON DELETE CASCADE,
  resource_kind TEXT NOT NULL CHECK (resource_kind IN ('MODEL','API_SERVICE','ACCOUNT')),
  resource_id TEXT,
  metric TEXT NOT NULL,
  capacity REAL CHECK (capacity IS NULL OR capacity >= 0),
  window_kind TEXT NOT NULL CHECK (window_kind IN ('MINUTE','DAILY','MONTHLY','LIFETIME')),
  source TEXT NOT NULL CHECK (source IN ('PROVIDER_API','PROVIDER_HEADER','GATEWAY_OBSERVED','MANUAL','UNKNOWN')),
  enabled INTEGER NOT NULL DEFAULT 1 CHECK (enabled IN (0,1)),
  updated_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS quota_snapshots (
  quota_snapshot_id TEXT PRIMARY KEY,
  provider_account_id TEXT NOT NULL REFERENCES provider_accounts(provider_account_id) ON DELETE CASCADE,
  resource_kind TEXT NOT NULL CHECK (resource_kind IN ('MODEL','API_SERVICE','ACCOUNT')),
  resource_id TEXT,
  metric TEXT NOT NULL,
  limit_value REAL CHECK (limit_value IS NULL OR limit_value >= 0),
  used_value REAL CHECK (used_value IS NULL OR used_value >= 0),
  remaining_value REAL CHECK (remaining_value IS NULL OR remaining_value >= 0),
  source TEXT NOT NULL CHECK (source IN ('PROVIDER_API','PROVIDER_HEADER','GATEWAY_OBSERVED','MANUAL','ESTIMATED','UNKNOWN')),
  observed_at TEXT NOT NULL DEFAULT (datetime('now')),
  valid_until TEXT,
  metadata_json TEXT NOT NULL DEFAULT '{}'
);
CREATE INDEX IF NOT EXISTS idx_quota_snapshots_latest ON quota_snapshots(provider_account_id, metric, observed_at DESC);

CREATE TABLE IF NOT EXISTS quota_windows (
  quota_window_id TEXT PRIMARY KEY,
  quota_policy_id TEXT NOT NULL REFERENCES quota_policies(quota_policy_id) ON DELETE CASCADE,
  window_start TEXT NOT NULL,
  window_end TEXT NOT NULL,
  reserved_units REAL NOT NULL DEFAULT 0 CHECK (reserved_units >= 0),
  committed_units REAL NOT NULL DEFAULT 0 CHECK (committed_units >= 0),
  UNIQUE(quota_policy_id, window_start, window_end)
);

CREATE TABLE IF NOT EXISTS operations (
  operation_id TEXT PRIMARY KEY,
  client_id TEXT NOT NULL REFERENCES clients(client_id),
  project_ref TEXT,
  idempotency_key TEXT NOT NULL,
  request_hash TEXT NOT NULL,
  request_json TEXT NOT NULL,
  task_alias TEXT NOT NULL,
  service_category TEXT NOT NULL CHECK (service_category IN ('MODEL_INFERENCE','EMBEDDING','RERANKING','SEARCH','EXTRACTION','IMAGE','VIDEO','AUDIO','COMPUTE','REST_API','OTHER')),
  execution_mode TEXT NOT NULL CHECK (execution_mode IN ('SMART','MANUAL')),
  execution_authority TEXT NOT NULL CHECK (execution_authority IN ('SMART_API_NATIVE','AI_GATEWAY')),
  status TEXT NOT NULL CHECK (status IN ('ACCEPTED','QUEUED','RUNNING','SUCCEEDED','FAILED','CANCELLED','PAUSED','WAITING_RECONCILIATION')),
  selected_provider_account_id TEXT REFERENCES provider_accounts(provider_account_id),
  selected_resource_kind TEXT CHECK (selected_resource_kind IN ('MODEL','API_SERVICE')),
  selected_resource_id TEXT,
  provider_request_id TEXT,
  result_json TEXT,
  result_object_key TEXT,
  result_checksum TEXT,
  error_class TEXT,
  error_code TEXT,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  started_at TEXT,
  completed_at TEXT,
  updated_at TEXT NOT NULL DEFAULT (datetime('now')),
  UNIQUE(client_id, idempotency_key)
);
CREATE INDEX IF NOT EXISTS idx_operations_client_time ON operations(client_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_operations_status_time ON operations(status, created_at);

CREATE TABLE IF NOT EXISTS operation_attempts (
  attempt_id TEXT PRIMARY KEY,
  operation_id TEXT NOT NULL REFERENCES operations(operation_id) ON DELETE CASCADE,
  attempt_number INTEGER NOT NULL CHECK (attempt_number > 0),
  provider_account_id TEXT REFERENCES provider_accounts(provider_account_id),
  resource_kind TEXT CHECK (resource_kind IN ('MODEL','API_SERVICE')),
  resource_id TEXT,
  execution_authority TEXT NOT NULL CHECK (execution_authority IN ('SMART_API_NATIVE','AI_GATEWAY')),
  status TEXT NOT NULL CHECK (status IN ('RESERVED','DISPATCHED','SUCCEEDED','FAILED','TIMEOUT','RECONCILIATION_REQUIRED','RECONCILED_ACCEPTED','RECONCILED_NOT_ACCEPTED')),
  provider_request_id TEXT,
  http_status INTEGER,
  latency_ms INTEGER CHECK (latency_ms IS NULL OR latency_ms >= 0),
  error_class TEXT,
  error_code TEXT,
  request_hash TEXT,
  response_hash TEXT,
  started_at TEXT NOT NULL DEFAULT (datetime('now')),
  completed_at TEXT,
  UNIQUE(operation_id, attempt_number)
);
CREATE INDEX IF NOT EXISTS idx_operation_attempts_operation ON operation_attempts(operation_id, attempt_number);

CREATE TABLE IF NOT EXISTS usage_events (
  usage_event_id TEXT PRIMARY KEY,
  operation_id TEXT NOT NULL REFERENCES operations(operation_id) ON DELETE CASCADE,
  attempt_id TEXT REFERENCES operation_attempts(attempt_id) ON DELETE SET NULL,
  provider_account_id TEXT REFERENCES provider_accounts(provider_account_id),
  resource_kind TEXT CHECK (resource_kind IN ('MODEL','API_SERVICE')),
  resource_id TEXT,
  input_units REAL CHECK (input_units IS NULL OR input_units >= 0),
  output_units REAL CHECK (output_units IS NULL OR output_units >= 0),
  total_units REAL CHECK (total_units IS NULL OR total_units >= 0),
  unit_name TEXT,
  usage_source TEXT NOT NULL CHECK (usage_source IN ('PROVIDER_REPORTED','GATEWAY_OBSERVED','ESTIMATED','MANUAL','UNKNOWN')),
  cost_microusd INTEGER CHECK (cost_microusd IS NULL OR cost_microusd >= 0),
  cost_currency TEXT CHECK (cost_currency IS NULL OR cost_currency = 'USD'),
  cost_source TEXT NOT NULL CHECK (cost_source IN ('PROVIDER_REPORTED','GATEWAY_OBSERVED','ESTIMATED','MANUAL','UNKNOWN')),
  latency_ms INTEGER CHECK (latency_ms IS NULL OR latency_ms >= 0),
  observed_at TEXT NOT NULL DEFAULT (datetime('now')),
  metadata_json TEXT NOT NULL DEFAULT '{}'
);
CREATE INDEX IF NOT EXISTS idx_usage_events_client_time ON usage_events(operation_id, observed_at DESC);

CREATE TABLE IF NOT EXISTS budget_reservations (
  budget_reservation_id TEXT PRIMARY KEY,
  budget_window_id TEXT NOT NULL REFERENCES budget_windows(budget_window_id),
  operation_id TEXT NOT NULL REFERENCES operations(operation_id) ON DELETE CASCADE,
  reserved_microusd INTEGER NOT NULL CHECK (reserved_microusd > 0),
  committed_microusd INTEGER CHECK (committed_microusd IS NULL OR committed_microusd >= 0),
  status TEXT NOT NULL CHECK (status IN ('RESERVED','COMMITTED','RELEASED','RECONCILIATION_REQUIRED')),
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  settled_at TEXT,
  UNIQUE(operation_id)
);

CREATE TABLE IF NOT EXISTS quota_reservations (
  quota_reservation_id TEXT PRIMARY KEY,
  quota_window_id TEXT NOT NULL REFERENCES quota_windows(quota_window_id),
  operation_id TEXT NOT NULL REFERENCES operations(operation_id) ON DELETE CASCADE,
  reserved_units REAL NOT NULL CHECK (reserved_units > 0),
  committed_units REAL CHECK (committed_units IS NULL OR committed_units >= 0),
  status TEXT NOT NULL CHECK (status IN ('RESERVED','COMMITTED','RELEASED','RECONCILIATION_REQUIRED')),
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  settled_at TEXT,
  UNIQUE(operation_id, quota_window_id)
);

CREATE TABLE IF NOT EXISTS callback_endpoints (
  callback_id TEXT PRIMARY KEY,
  client_id TEXT NOT NULL REFERENCES clients(client_id) ON DELETE CASCADE,
  label TEXT NOT NULL,
  endpoint_url TEXT NOT NULL,
  secret_key_version TEXT REFERENCES encryption_key_versions(key_version),
  secret_nonce TEXT,
  secret_ciphertext TEXT,
  enabled INTEGER NOT NULL DEFAULT 0 CHECK (enabled IN (0,1)),
  verified_at TEXT,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  CHECK ((secret_key_version IS NULL AND secret_nonce IS NULL AND secret_ciphertext IS NULL) OR (secret_key_version IS NOT NULL AND secret_nonce IS NOT NULL AND secret_ciphertext IS NOT NULL))
);

CREATE TABLE IF NOT EXISTS operation_events (
  event_id TEXT PRIMARY KEY,
  operation_id TEXT NOT NULL REFERENCES operations(operation_id) ON DELETE CASCADE,
  event_sequence INTEGER NOT NULL CHECK (event_sequence > 0),
  event_type TEXT NOT NULL,
  payload_json TEXT NOT NULL,
  callback_id TEXT REFERENCES callback_endpoints(callback_id),
  delivery_status TEXT NOT NULL DEFAULT 'NOT_REQUIRED' CHECK (delivery_status IN ('NOT_REQUIRED','PENDING','DELIVERED','RETRYING','DEAD')),
  delivery_attempts INTEGER NOT NULL DEFAULT 0 CHECK (delivery_attempts >= 0),
  next_delivery_at TEXT,
  delivered_at TEXT,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  UNIQUE(operation_id, event_sequence)
);

CREATE TABLE IF NOT EXISTS audit_events (
  audit_event_id TEXT PRIMARY KEY,
  actor_type TEXT NOT NULL CHECK (actor_type IN ('OPERATOR','CLIENT','SYSTEM')),
  actor_id TEXT,
  action TEXT NOT NULL,
  target_type TEXT NOT NULL,
  target_id TEXT,
  safe_metadata_json TEXT NOT NULL DEFAULT '{}',
  created_at TEXT NOT NULL DEFAULT (datetime('now'))
);
CREATE INDEX IF NOT EXISTS idx_audit_events_time ON audit_events(created_at DESC);

CREATE TABLE IF NOT EXISTS alert_rules (
  alert_rule_id TEXT PRIMARY KEY,
  alert_type TEXT NOT NULL,
  severity TEXT NOT NULL CHECK (severity IN ('INFO','WARNING','CRITICAL')),
  enabled INTEGER NOT NULL DEFAULT 1 CHECK (enabled IN (0,1)),
  cooldown_seconds INTEGER NOT NULL DEFAULT 3600 CHECK (cooldown_seconds >= 0),
  threshold_json TEXT NOT NULL DEFAULT '{}',
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  updated_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS alert_events (
  alert_event_id TEXT PRIMARY KEY,
  alert_rule_id TEXT NOT NULL REFERENCES alert_rules(alert_rule_id),
  fingerprint TEXT NOT NULL,
  status TEXT NOT NULL CHECK (status IN ('OPEN','ACKNOWLEDGED','RESOLVED','SUPPRESSED')),
  safe_message TEXT NOT NULL,
  first_seen_at TEXT NOT NULL DEFAULT (datetime('now')),
  last_seen_at TEXT NOT NULL DEFAULT (datetime('now')),
  last_notified_at TEXT,
  occurrence_count INTEGER NOT NULL DEFAULT 1 CHECK (occurrence_count >= 1),
  UNIQUE(alert_rule_id, fingerprint)
);
CREATE INDEX IF NOT EXISTS idx_alert_events_status ON alert_events(status, last_seen_at DESC);
