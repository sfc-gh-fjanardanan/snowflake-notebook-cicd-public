module "notebook_project" {
  source = "../../modules/notebook_project"

  database_name  = var.database_name
  schema_name    = var.schema_name
  env            = var.env
  project_name   = var.project_name
  notebook_file  = var.notebook_file
  warehouse_name = var.warehouse_name
}

variable "database_name" {
  type = string
}

variable "schema_name" {
  type    = string
  default = "NOTEBOOKS"
}

variable "env" {
  type = string
}

variable "project_name" {
  type = string
}

variable "notebook_file" {
  type    = string
  default = "Test.ipynb"
}

variable "warehouse_name" {
  type = string
}

output "database_name" {
  value = module.notebook_project.database_name
}

output "schema_name" {
  value = module.notebook_project.schema_name
}

output "stage_fqn" {
  value = module.notebook_project.stage_fqn
}
