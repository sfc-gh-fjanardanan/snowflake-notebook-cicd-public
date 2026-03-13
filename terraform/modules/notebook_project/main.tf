terraform {
  required_providers {
    snowflake = {
      source  = "snowflakedb/snowflake"
      version = "~> 2.14"
    }
  }
}

resource "snowflake_execute" "create_database" {
  execute = "CREATE DATABASE IF NOT EXISTS ${var.database_name}"
  revert  = "DROP DATABASE IF EXISTS ${var.database_name}"
  query   = "SHOW DATABASES LIKE '${var.database_name}'"
}

resource "snowflake_execute" "create_schema" {
  depends_on = [snowflake_execute.create_database]
  execute    = "CREATE SCHEMA IF NOT EXISTS ${var.database_name}.${var.schema_name}"
  revert     = "DROP SCHEMA IF EXISTS ${var.database_name}.${var.schema_name}"
  query      = "SHOW SCHEMAS LIKE '${var.schema_name}' IN DATABASE ${var.database_name}"
}

resource "snowflake_execute" "create_stage" {
  depends_on = [snowflake_execute.create_schema]
  execute    = "CREATE STAGE IF NOT EXISTS ${var.database_name}.${var.schema_name}.${var.env}_NOTEBOOK_STAGE"
  revert     = "DROP STAGE IF EXISTS ${var.database_name}.${var.schema_name}.${var.env}_NOTEBOOK_STAGE"
  query      = "SHOW STAGES LIKE '${var.env}_NOTEBOOK_STAGE' IN SCHEMA ${var.database_name}.${var.schema_name}"
}

resource "snowflake_execute" "create_npo" {
  depends_on = [snowflake_execute.create_stage]

  execute = <<-EOT
    CREATE NOTEBOOK PROJECT IF NOT EXISTS
      ${var.database_name}.${var.schema_name}.${var.project_name}
      FROM '@${var.database_name}.${var.schema_name}.${var.env}_NOTEBOOK_STAGE'
  EOT

  revert = "DROP NOTEBOOK PROJECT IF EXISTS ${var.database_name}.${var.schema_name}.${var.project_name}"

  query = "SHOW NOTEBOOK PROJECTS LIKE '${var.project_name}' IN SCHEMA ${var.database_name}.${var.schema_name}"
}
