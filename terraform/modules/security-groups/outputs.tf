output "app_security_group_id" {
  description = "ID of the application security group"
  value       = aws_security_group.app.id
}

output "db_security_group_id" {
  description = "ID of the RDS security group"
  value       = aws_security_group.db.id
}

output "bastion_security_group_id" {
  description = "ID of the bastion security group (new or existing)"
  value       = var.bastion_security_group_id != "" ? var.bastion_security_group_id : aws_security_group.bastion[0].id
}
