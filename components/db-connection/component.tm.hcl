define "component" "metadata" {
  class       = "components/db-connection"
  version     = "0.1.0"
  name        = "db-connection"
  description = "Outputs-sharing inputs for a postgres-db instance stack: var.db_address, var.db_port, var.db_name, var.db_resource_id"
}

define "component" {
  input "instance_stack_id" {
    type        = string
    description = "stack id of the postgres-db instance stack"
  }
}
