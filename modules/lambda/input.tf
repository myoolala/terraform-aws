###########################################################################
###############                   Required                  ###############
###########################################################################

variable "function_name" {
  type        = string
  description = "Name for the new lambda function"
}

###########################################################################
###############                   Optional                  ###############
###########################################################################

variable "role" {
  type        = string
  description = "Existing role to attach to the lambda if desired"
  default     = null
}

variable "file_path" {
  type        = string
  description = "Path to the zip file to deploy if one is available"
  default     = null
}

variable "bucket" {
  type        = string
  description = "Name of the bucket to pull the code from"
  default     = null
}

variable "key" {
  type        = string
  description = "S3 Key of the source zip file"
  default     = null
}

variable "runtime" {
  type        = string
  description = "Runtime to use for the lambda"
  default     = "nodejs24.x"
}

variable "layers" {
  type        = list(string)
  description = "Optional list of Lambda Layer ARNs to attach."
  default     = []
}

# @Link: https://docs.aws.amazon.com/lambda/latest/dg/configuration-memory.html#configuration-memory-use-cases
variable "memory" {
  type        = number
  description = "Memory allocation per runtime for the lambda"
  default     = 128
}

variable "storage" {
  type        = number
  description = "Ephemeral storage allocation per runtime for the lambda"
  default     = 512
}

variable "handler" {
  type        = string
  description = "Handler function"
  default     = "index.handler"
}

variable "log_retention" {
  type        = number
  description = "Number in days to store logs in cloudwatch"
  default     = 7
}

variable "environment_vars" {
  type        = map(string)
  default     = null
  description = "Environment variables to pass into the lambda"
}

variable "secrets" {
  type = object({
    arns     = list(string)
    kms_keys = list(string)
  })
  description = "List of secrets and associated kms keys the lambda will need access to"
  default = {
    arns     = []
    kms_keys = []
  }
}

variable "permissions" {
  type        = any
  description = "Additional permissions the lambda will need json encoded"
  default     = null
}

variable "vpc_config" {
  type = object({
    subnet_ids         = list(string)
    security_group_ids = list(string)
  })
  description = "VPC config for the lambda"
  default     = null
}

variable "timeout" {
  type        = number
  description = "Lambda timeout allowed"
  default     = 3
}

variable "tg_arns" {
  type        = list(string)
  description = "List of target group ARN's to attach to the lamdba"
  default     = []
}

variable "schedule" {
  type        = string
  description = "Cron schedule to invoke the lambda on if there is one"
  default     = null
}

variable "schedule_input" {
  type        = string
  description = "JSON encoded string of any information to pass in when the schedule triggers the lambda"
  default     = null
}

variable "code_hash256" {
  type        = string
  description = "SHA256 hash of the input code if there you wish to use terraform to trigger updates when the source code changes"
  default     = null
}

variable "tags" {
  type        = map(string)
  description = "Default tags to apply to all resources in the module"
  default = {
  }
}