// TERRAMATE: GENERATED AUTOMATICALLY DO NOT EDIT

input "db_address" {
  backend       = "default"
  from_stack_id = "service-orders-api-infra-ci-dev-db-orders-instance"
  mock          = "mock.rds.example.com"
  value         = outputs.db_address.value
}
input "db_port" {
  backend       = "default"
  from_stack_id = "service-orders-api-infra-ci-dev-db-orders-instance"
  mock          = 5432
  value         = outputs.db_port.value
}
input "db_name" {
  backend       = "default"
  from_stack_id = "service-orders-api-infra-ci-dev-db-orders-instance"
  mock          = "mock"
  value         = outputs.db_name.value
}
input "db_resource_id" {
  backend       = "default"
  from_stack_id = "service-orders-api-infra-ci-dev-db-orders-instance"
  mock          = "db-MOCKMOCKMOCKMOCKMOCKMOCK"
  value         = outputs.db_resource_id.value
}
