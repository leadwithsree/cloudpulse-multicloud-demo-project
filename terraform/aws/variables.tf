variable "name" {
  type    = string
  default = "cloudpulse"
}
variable "region" {
  type    = string
  default = "ap-south-1"
}
variable "instance_type" {
  type    = string
  default = "t3.medium"
}
variable "admin_cidr_blocks" {
  description = "Your public IP in CIDR notation, e.g. 203.0.113.10/32. Do not use 0.0.0.0/0."
  type        = list(string)
}
