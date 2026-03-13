import os
from snowflake.snowpark import Session


def get_snowpark_session() -> Session:
    try:
        from snowflake.snowpark.context import get_active_session
        session = get_active_session()
        print("Using active Snowflake session (notebook environment)")
        return session
    except Exception:
        pass

    if os.environ.get("SNOWFLAKE_ACCOUNT") and os.environ.get("SNOWFLAKE_USER"):
        print("Creating session from environment variables")
        return _create_session_from_env()

    print("Creating session from connections.toml")
    return Session.builder.getOrCreate()


def _create_session_from_env() -> Session:
    connection_params = {
        "account": os.environ["SNOWFLAKE_ACCOUNT"],
        "user": os.environ["SNOWFLAKE_USER"],
    }

    if os.environ.get("SNOWFLAKE_PRIVATE_KEY_PATH"):
        private_key_path = os.environ["SNOWFLAKE_PRIVATE_KEY_PATH"]
        with open(private_key_path, "rb") as key_file:
            private_key_data = key_file.read()

        from cryptography.hazmat.backends import default_backend
        from cryptography.hazmat.primitives import serialization

        passphrase = os.environ.get("SNOWFLAKE_PRIVATE_KEY_PASSPHRASE")
        private_key = serialization.load_pem_private_key(
            private_key_data,
            password=passphrase.encode() if passphrase else None,
            backend=default_backend(),
        )
        private_key_bytes = private_key.private_bytes(
            encoding=serialization.Encoding.DER,
            format=serialization.PrivateFormat.PKCS8,
            encryption_algorithm=serialization.NoEncryption(),
        )
        connection_params["private_key"] = private_key_bytes
    else:
        password = os.environ.get("SNOWFLAKE_PASSWORD")
        if not password:
            raise ValueError(
                "No authentication method configured. "
                "Set SNOWFLAKE_PRIVATE_KEY_PATH for key-pair auth "
                "or SNOWFLAKE_PASSWORD for password auth."
            )
        connection_params["password"] = password

    optional_params = {
        "warehouse": "SNOWFLAKE_WAREHOUSE",
        "database": "SNOWFLAKE_DATABASE",
        "schema": "SNOWFLAKE_SCHEMA",
        "role": "SNOWFLAKE_ROLE",
    }
    for param_name, env_var in optional_params.items():
        value = os.environ.get(env_var)
        if value:
            connection_params[param_name] = value

    return Session.builder.configs(connection_params).create()
