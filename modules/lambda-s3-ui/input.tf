################################################################################
################                    Required                    ################
################################################################################

variable "lambda_name" {
  type        = string
  description = "Name for the lambda function"
}

variable "alb_tg_arn" {
  type        = string
  description = "ARN of the ALB Target group that forward requests to the lambda"
}

variable "config" {
  type = object({
    bucket                                  = string,
    prefix                                  = string,
    storage_kms_keys                        = optional(list(string), [])
    log_level                               = optional(string, "INFO"),
    gz_assets                               = optional(bool, false)
    cache_mapping                           = optional(map(any), null)
    server_cache_ms                         = optional(number, 5 * 60 * 1000)
    enable_spa                              = optional(bool, false)
    default_file_path                       = optional(string, "index.html")
    default_response_headers                = optional(map(any), null)
    enabled_pre_signed_urls_for_large_files = optional(bool, false)
  })
  description = "Configuration for the lambda function code"
}

################################################################################
################                    Required                    ################
################################################################################

variable "environment_vars" {
  type        = map(string)
  description = "Environment variables to pass into the lambda"
  default     = null
}

variable "bucket_name" {
  type        = string
  description = "Name of the bucket the code will be stored in"
  default     = null
}

variable "bucket_key" {
  type        = string
  description = "S3 URI for the lambda zip file"
  default     = null
}

variable "sg_config" {
  type = object({
    create = bool
    vpc_id = string
    # Default is fine if the lambda is internal but sends responses over the internet,
    # narrow it down when using VPC endpoints
    egress_cidrs = optional(list(string), ["0.0.0.0/0"])
    egress_sgs   = optional(list(string), [])
  })
  description = "Existing security group to use if there is one"
  default = {
    create = false
    vpc_id = null
  }
}

variable "vpc_config" {
  type = object({
    subnets = list(string)
    sg_ids  = optional(list(string), [])
  })
  description = "VPC config to use"
  default     = null
}

variable "metrics_config" {
  type = object({
    enabled   = bool
    namespace = optional(string, null)
  })
  description = "Whether the lambda should create an embbeded metric for the domain that was hit"
  default = {
    enabled = false
  }
}

variable "auto_gzip_compress" {
  type        = bool
  description = "Have the lambda return a GZIP'd compressed payload back to the load balancer. This is most ideal for large dependency files that exceed 1MB"
  default     = true
}

variable "tags" {
  type        = map(string)
  description = "Default tags to apply to all resources in the module"
  default = {
  }
}