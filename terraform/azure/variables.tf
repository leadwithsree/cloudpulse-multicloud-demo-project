variable "subscription_id" {
  description = "Azure subscription ID"
  type        = string
}
variable "name" {
  type    = string
  default = "cloudpulse"
}
variable "location" {
  type    = string
  default = "Central India"
}
variable "node_count" {
  type    = number
  default = 2
}
variable "vm_size" {
  type    = string
  default = "Standard_D2s_v5"
}
