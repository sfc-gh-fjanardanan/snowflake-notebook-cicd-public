output "database_name" {
  value = var.database_name
}

output "schema_name" {
  value = var.schema_name
}

output "stage_name" {
  value = "${var.env}_NOTEBOOK_STAGE"
}

output "stage_fqn" {
  value = "${var.database_name}.${var.schema_name}.${var.env}_NOTEBOOK_STAGE"
}
