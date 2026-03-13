variable "database_name" {
  type        = string
  description = "Snowflake database name for the environment"
}

variable "schema_name" {
  type        = string
  description = "Snowflake schema name for notebook objects"
  default     = "NOTEBOOKS"
}

variable "env" {
  type        = string
  description = "Environment identifier (DEV or PROD)"
}

variable "project_name" {
  type        = string
  description = "Name of the Notebook Project Object"
}

variable "notebook_file" {
  type        = string
  description = "Main notebook filename"
  default     = "Test.ipynb"
}

variable "warehouse_name" {
  type        = string
  description = "Warehouse for notebook execution"
}
