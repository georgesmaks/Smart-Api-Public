from pathlib import Path
import json
import re
import sqlite3

from jsonschema import Draft202012Validator, FormatChecker, ValidationError

ROOT = Path(__file__).resolve().parents[1]
FORMAT_CHECKER = FormatChecker()


def load_schema(name):
    schema = json.loads((ROOT / "contracts" / name).read_text())
    Draft202012Validator.check_schema(schema)
    return schema


def test_contracts():
    request_schema = load_schema("operation-request.schema.json")
    response_schema = load_schema("operation-response.schema.json")
    resource_schema = load_schema("resource.schema.json")

    request_validator = Draft202012Validator(request_schema, format_checker=FORMAT_CHECKER)
    response_validator = Draft202012Validator(response_schema, format_checker=FORMAT_CHECKER)
    resource_validator = Draft202012Validator(resource_schema, format_checker=FORMAT_CHECKER)

    request = {
        "contract_version": "v1",
        "task_alias": "text.generate",
        "service_category": "MODEL_INFERENCE",
        "input": {"prompt": "validation-only"},
        "execution_mode": "SMART",
        "constraints": {"max_cost_usd": "0.025001"},
    }
    request_validator.validate(request)

    # Manual mode must name an exact provider account and resource.
    manual_request = {
        **request,
        "execution_mode": "MANUAL",
        "provider_account_preference": "account-primary",
        "resource_preference": "model-exact-id",
    }
    request_validator.validate(manual_request)
    for field in ("provider_account_preference", "resource_preference"):
        invalid_manual = dict(manual_request)
        invalid_manual.pop(field)
        try:
            request_validator.validate(invalid_manual)
        except ValidationError:
            pass
        else:
            raise AssertionError(f"Manual request was accepted without {field}")

    invalid_requests = [
        {**request, "unexpected_field": "not-allowed"},
        {**request, "service_category": "CONTENT_PIPELINE"},
        {**request, "constraints": {"max_cost_usd": 0.025}},
        {**request, "constraints": {"max_cost_usd": "0.0000001"}},
        {**request, "constraints": {"max_cost_usd": "0"}},
        {**request, "constraints": {"max_cost_usd": "0.000000"}},
    ]
    for sample in invalid_requests:
        try:
            request_validator.validate(sample)
        except ValidationError:
            pass
        else:
            raise AssertionError(f"Invalid request was accepted: {sample!r}")

    response_validator.validate({
        "operation_id": "op-validation",
        "status": "ACCEPTED",
        "created_at": "2026-12-09T00:00:00Z",
        "execution_authority": "SMART_API_NATIVE",
        "cost": {
            "amount_usd": "0.025001",
            "source": "ESTIMATED",
            "observed_at": "2026-12-09T00:00:00Z",
        },
    })

    # A response may not expose undeclared top-level data.
    try:
        response_validator.validate({
            "operation_id": "op-invalid",
            "status": "ACCEPTED",
            "created_at": "2026-12-09T00:00:00Z",
            "execution_authority": "SMART_API_NATIVE",
            "secret": "must-not-appear",
        })
        raise AssertionError("Response accepted an undeclared secret field")
    except ValidationError:
        pass

    valid_resource = {
        "resource_kind": "MODEL",
        "provider_account_id": "account-validation",
        "provider_resource_ref": "provider-model-id",
        "display_name": "Validation Model",
        "protocol": "OPENAI_CHAT_COMPLETIONS",
        "catalogue_origin": "ACCOUNT_DISCOVERY",
        "metadata_provenance": "OFFICIAL_API",
        "operator_state": "DISABLED",
        "test_status": "NOT_TESTED",
        "availability": "UNKNOWN",
        "capabilities": ["text.generate", "vision.input"],
    }
    resource_validator.validate(valid_resource)
    invalid_resource = dict(valid_resource)
    invalid_resource.pop("protocol")
    try:
        resource_validator.validate(invalid_resource)
    except ValidationError:
        pass
    else:
        raise AssertionError("Resource without protocol was accepted")


def test_database():
    schema = (ROOT / "database" / "schema.sql").read_text()
    db = sqlite3.connect(":memory:")
    db.execute("PRAGMA foreign_keys = ON")
    db.executescript(schema)

    request_contract = json.loads((ROOT / "contracts" / "operation-request.schema.json").read_text())
    contract_categories = set(request_contract["properties"]["service_category"]["enum"])
    for table_sql_name in ("operations", "routing_policies"):
        table_sql = db.execute(
            "SELECT sql FROM sqlite_master WHERE type='table' AND name=?",
            (table_sql_name,),
        ).fetchone()[0]
        marker = "service_category TEXT NOT NULL CHECK (service_category IN ("
        assert marker in table_sql, f"{table_sql_name} is missing service_category CHECK"
        category_section = table_sql.split(marker, 1)[1].split("))", 1)[0]
        db_categories = set(re.findall(r"'([A-Z_]+)'", category_section))
        assert db_categories == contract_categories, (
            f"{table_sql_name} categories differ from public contract: "
            f"missing={contract_categories - db_categories}, extra={db_categories - contract_categories}"
        )

    tables = {
        row[0] for row in db.execute(
            "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'"
        )
    }
    required = {
        "schema_migrations", "clients", "client_api_keys", "providers",
        "provider_accounts", "credentials", "encryption_key_versions",
        "credential_secrets", "models", "api_services", "discovery_runs",
        "discovery_snapshot_items", "resource_aliases", "routing_policies",
        "budget_policies", "budget_windows", "budget_reservations",
        "quota_policies", "quota_snapshots", "quota_windows",
        "quota_reservations", "operations", "operation_attempts",
        "usage_events", "callback_endpoints", "operation_events",
        "audit_events", "alert_rules", "alert_events",
    }
    assert required.issubset(tables), f"Missing tables: {sorted(required - tables)}"

    db.execute("INSERT INTO clients(client_id,display_name) VALUES('client-a','Client A')")
    db.execute(
        "INSERT INTO providers(provider_id,display_name,provider_type,adapter_key) "
        "VALUES('provider-a','Provider A','MODEL_PROVIDER','provider_a')"
    )
    db.execute(
        "INSERT INTO provider_accounts(provider_account_id,provider_id,label) "
        "VALUES('account-a','provider-a','Primary')"
    )
    db.execute(
        "INSERT INTO models(model_id,provider_account_id,provider_model_ref,display_name,"
        "model_family,api_protocol,catalogue_origin) "
        "VALUES('model-a','account-a','model-a','Model A','TEXT',"
        "'OPENAI_CHAT_COMPLETIONS','ACCOUNT_DISCOVERY')"
    )
    db.execute(
        "INSERT INTO api_services(api_service_id,provider_account_id,provider_service_ref,"
        "display_name,service_category,base_url,api_protocol,catalogue_origin) "
        "VALUES('service-a','account-a','service-a','Search A','SEARCH',"
        "'https://example.invalid','REST','MANUAL')"
    )
    for table, key, row_id in (
        ("models", "model_id", "model-a"),
        ("api_services", "api_service_id", "service-a"),
    ):
        state = db.execute(
            f"SELECT operator_state, test_status FROM {table} WHERE {key}=?",
            (row_id,),
        ).fetchone()
        assert state == ("DISABLED", "NOT_TESTED"), f"{table} must start disabled and untested"

    credential_columns = {
        row[1] for row in db.execute("PRAGMA table_info(credentials)")
    }
    forbidden_secret_columns = {"api_key", "secret_value", "plaintext_secret", "password"}
    assert not (forbidden_secret_columns & credential_columns)
    cipher_columns = {
        row[1] for row in db.execute("PRAGMA table_info(credential_secrets)")
    }
    assert {"key_version", "nonce", "ciphertext"}.issubset(cipher_columns)

    expected_money_columns = {
        "budget_policies": {"budget_limit_microusd", "max_operation_cost_microusd"},
        "budget_windows": {"reserved_microusd", "committed_microusd"},
        "budget_reservations": {"reserved_microusd", "committed_microusd"},
        "usage_events": {"cost_microusd"},
    }
    for table, columns in expected_money_columns.items():
        info = {row[1]: row[2].upper() for row in db.execute(f"PRAGMA table_info({table})")}
        assert columns.issubset(info), f"{table} missing money columns: {columns - info.keys()}"
        assert all(info[name] == "INTEGER" for name in columns)

    base_operation = (
        "INSERT INTO operations(operation_id,client_id,idempotency_key,request_hash,"
        "request_json,task_alias,service_category,execution_mode,execution_authority,status) "
        "VALUES(?,?,?,?,?,?,?,?,?,?)"
    )
    db.execute(base_operation, (
        "op-a","client-a","idem-key","hash-a","{}","text.generate",
        "MODEL_INFERENCE","SMART","SMART_API_NATIVE","ACCEPTED"
    ))
    try:
        db.execute(base_operation, (
            "op-b","client-a","idem-key","hash-b","{}","text.generate",
            "MODEL_INFERENCE","SMART","SMART_API_NATIVE","ACCEPTED"
        ))
        raise AssertionError("Duplicate idempotency key was accepted")
    except sqlite3.IntegrityError:
        pass

    for insert_sql, label in [
        (
            "INSERT INTO operations(operation_id,client_id,idempotency_key,request_hash,"
            "request_json,task_alias,service_category,execution_mode,execution_authority,status) "
            "VALUES('op-invalid','client-a','id-invalid','hash','{}','task','NOT_A_CATEGORY',"
            "'SMART','SMART_API_NATIVE','ACCEPTED')",
            "operations"
        ),
        (
            "INSERT INTO routing_policies(routing_policy_id,task_alias,service_category) "
            "VALUES('route-invalid','task','NOT_A_CATEGORY')",
            "routing_policies"
        ),
    ]:
        try:
            db.execute(insert_sql)
            raise AssertionError(f"Invalid service category was accepted in {label}")
        except sqlite3.IntegrityError:
            pass

    db.execute(
        "INSERT INTO budget_policies(budget_policy_id,client_id,label,budget_limit_microusd,"
        "max_operation_cost_microusd,window_kind) "
        "VALUES('budget-a','client-a','test',1000000,100000,'MONTHLY')"
    )
    try:
        db.execute(
            "INSERT INTO budget_windows(budget_window_id,budget_policy_id,window_start,"
            "window_end,reserved_microusd) VALUES('window-negative','budget-a',"
            "'2026-12-01','2027-01-01',-1)"
        )
        raise AssertionError("Negative monetary reservation was accepted")
    except sqlite3.IntegrityError:
        pass

    db.execute("INSERT INTO clients(client_id,display_name) VALUES('client-b','Client B')")
    db.execute(base_operation, (
        "op-client-b","client-b","idem-key","hash-a","{}","text.generate",
        "MODEL_INFERENCE","SMART","SMART_API_NATIVE","ACCEPTED"
    ))

    db.execute(
        "INSERT INTO routing_policies(routing_policy_id,task_alias,service_category) "
        "VALUES('route-global','text.generate','MODEL_INFERENCE')"
    )
    try:
        db.execute(
            "INSERT INTO routing_policies(routing_policy_id,task_alias,service_category) "
            "VALUES('route-global-duplicate','text.generate','MODEL_INFERENCE')"
        )
        raise AssertionError("Duplicate global routing policy was accepted")
    except sqlite3.IntegrityError:
        pass

    # Quota/counter fields must reject negative values.
    try:
        db.execute(
            "INSERT INTO quota_policies(quota_policy_id,provider_account_id,resource_kind,"
            "metric,capacity,window_kind,source) "
            "VALUES('quota-negative','account-a','ACCOUNT','requests',-1,'DAILY','MANUAL')"
        )
        raise AssertionError("Negative quota capacity was accepted")
    except sqlite3.IntegrityError:
        pass

    fk_errors = list(db.execute("PRAGMA foreign_key_check"))
    assert not fk_errors, fk_errors
    return len(tables)


def main():
    test_contracts()
    table_count = test_database()
    print(
        f"FOUNDATION PASS: {table_count} tables; SQLite schema executes; "
        "foreign keys valid; secret metadata separation; discovered resources disabled; "
        "idempotency unique per client; category constraints enforced; "
        "integer micro-USD accounting; Draft 2020-12 contracts and negative cases pass"
    )


if __name__ == "__main__":
    main()
