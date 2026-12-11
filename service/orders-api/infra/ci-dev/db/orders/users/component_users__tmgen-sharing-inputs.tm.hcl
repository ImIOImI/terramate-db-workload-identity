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
input "master_secret_arn" {
  backend       = "default"
  from_stack_id = "service-orders-api-infra-ci-dev-db-orders-instance"
  mock          = "arn:aws:secretsmanager:us-east-1:000000000000:secret:mock"
  value         = outputs.master_secret_arn.value
}
