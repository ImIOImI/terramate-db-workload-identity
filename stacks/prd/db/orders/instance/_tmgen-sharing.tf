// TERRAMATE: GENERATED AUTOMATICALLY DO NOT EDIT

output "db_address" {
  value = aws_db_instance.this.address
}
output "db_port" {
  value = aws_db_instance.this.port
}
output "db_name" {
  value = aws_db_instance.this.db_name
}
output "db_resource_id" {
  value = aws_db_instance.this.resource_id
}
output "master_secret_arn" {
  value = aws_db_instance.this.master_user_secret[0].secret_arn
}
