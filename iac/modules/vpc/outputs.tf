output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.this.id
}

output "private_subnet_ids" {
  description = "IDs of the private subnets"
  value       = [for subnet in aws_subnet.private : subnet.id]
}

output "private_route_table_ids" {
  description = "IDs of the private route tables"
  value       = [for route_table in aws_route_table.private : route_table.id]
}

output "lambda_security_group_id" {
  description = "ID of the Lambda security group"
  value       = aws_security_group.lambda.id
}

output "dynamodb_endpoint_id" {
  description = "ID of the DynamoDB gateway endpoint"
  value       = aws_vpc_endpoint.dynamodb.id
}

output "flow_log_id" {
  description = "ID of the VPC Flow Log"
  value       = aws_flow_log.this.id
}