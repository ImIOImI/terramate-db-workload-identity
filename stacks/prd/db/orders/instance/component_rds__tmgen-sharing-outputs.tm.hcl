// TERRAMATE: GENERATED AUTOMATICALLY DO NOT EDIT

output "db_address" {
  backend = "default"
  value   = aws_db_instance.this.address
}
output "db_port" {
  backend = "default"
  value   = aws_db_instance.this.port
}
output "db_name" {
  backend = "default"
  value   = aws_db_instance.this.db_name
}
output "db_resource_id" {
  backend = "default"
  value   = aws_db_instance.this.resource_id
}
output "master_secret_arn" {
  backend = "default"
  value   = aws_db_instance.this.master_user_secret[0].secret_arn
}
