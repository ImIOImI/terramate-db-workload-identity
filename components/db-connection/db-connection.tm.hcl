generate_hcl "_tmgen-sharing-inputs.tm.hcl" {
  content {
    input "db_address" {
      backend       = "default"
      from_stack_id = component.input.instance_stack_id.value
      value         = outputs.db_address.value
      mock          = "mock.rds.example.com"
    }
    input "db_port" {
      backend       = "default"
      from_stack_id = component.input.instance_stack_id.value
      value         = outputs.db_port.value
      mock          = 5432
    }
    input "db_name" {
      backend       = "default"
      from_stack_id = component.input.instance_stack_id.value
      value         = outputs.db_name.value
      mock          = "mock"
    }
    input "db_resource_id" {
      backend       = "default"
      from_stack_id = component.input.instance_stack_id.value
      value         = outputs.db_resource_id.value
      mock          = "db-MOCKMOCKMOCKMOCKMOCKMOCK"
    }
  }
}
