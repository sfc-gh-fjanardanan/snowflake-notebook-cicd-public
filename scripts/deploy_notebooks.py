import os
import sys
from snowflake.snowpark import Session


def main(session: Session, database_name: str, schema_name: str, notebook_project_name: str, local_folder_path: str, stage_name: str) -> str:
    stage_fqn = f"@{database_name}.{schema_name}.{stage_name}"
    print(f"Using stage: {stage_fqn}")

    print(f"Uploading files from: {local_folder_path}")
    session.file.put(
        f"file://{local_folder_path}/*",
        stage_fqn,
        auto_compress=False,
        overwrite=True,
    )

    print(f"Checking if notebook project exists: {notebook_project_name}")
    result = session.sql(f"SHOW NOTEBOOK PROJECTS IN {database_name}.{schema_name}").collect()
    project_exists = any(row["name"] == notebook_project_name for row in result)

    full_project_name = f"{database_name}.{schema_name}.{notebook_project_name}"

    if project_exists:
        print("Notebook project exists, adding new version...")
        session.sql(f"ALTER NOTEBOOK PROJECT {full_project_name} ADD VERSION FROM '{stage_fqn}'").collect()
    else:
        print("Creating new notebook project...")
        session.sql(f"CREATE NOTEBOOK PROJECT {full_project_name} FROM '{stage_fqn}'").collect()

    return f"Notebook project {full_project_name} deployed successfully"


if __name__ == "__main__":
    from session_utils import get_snowpark_session

    session = get_snowpark_session()

    if len(sys.argv) > 5:
        print(main(session, sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5]))
    else:
        print("Usage: python deploy_notebooks.py <database> <schema> <notebook_project> <local_folder_path> <stage_name>")
