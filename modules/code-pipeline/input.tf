variable "name" {
  type        = string
  description = "Name for the pipeline"
}

# Man this thing looks horrid and I know what horrid looks like. I have a mirror
# Refactor to 2 inputs with an expected mapping between them?
variable "stages" {
  type = list(object({
    name = string
    actions = list(object({
      name             = string
      category         = string
      owner            = optional(string, "AWS")
      provider         = string
      input_artifacts  = optional(list(string), [])
      output_artifacts = optional(list(string), [])
      version          = string
      configuration    = map(any)
      codebuild_project = optional(object({
        create         = bool
        name           = optional(string, null)
        description    = optional(string, null)
        buildspec_path = optional(string, null)
        permissions    = optional(string, null)
        environment = optional(object({
          compute_type                = optional(string, "BUILD_GENERAL1_SMALL")
          image                       = optional(string, "aws/codebuild/amazonlinux-x86_64-standard:5.0")
          type                        = optional(string, "LINUX_CONTAINER")
          image_pull_credentials_type = optional(string, "CODEBUILD")
          privileged_mode             = optional(bool, false)
          environment_variables = optional(list(object({
            name  = string
            value = string
            type  = optional(string, null)
          })), [])
        }), {})
        vpc_config = optional(object({
          vpc_id      = string
          subnet_ids  = list(string)
          subnet_arns = list(string)
          sg_ids      = optional(list(string), [])
          create_sg   = optional(bool, false)
        }), null)
        cache = optional(object({
          type     = string
          location = optional(string, null)
          modes    = optional(list(string), null)
          }), {
          type = "NO_CACHE"
        })
        }), {
        create = false
      })
    }))
  }))
  description = "List of stages to build and use"
}

variable "artifact_store" {
  type = object({
    create      = bool
    bucket_id   = optional(string, null)
    bucket_arn  = optional(string, null)
    kms_key_arn = optional(string, null)
  })
  description = "Artifact store to use with the pipeline if there is one"
  default = {
    create = false
  }
}

variable "iam_role" {
  type        = string
  description = "Existing IAM role to use for the pipeline. Leave null to create one"
  default     = null
}

variable "permissions" {
  type        = string
  description = "Optional json string of permissions to add to the role"
  default     = null
}

variable "tags" {
  type        = map(string)
  description = "Default tags to apply to all resources in the module"
  default = {
  }
}