####################################################################################################
####################                             Artifacts                      ####################
####################################################################################################
resource "random_string" "suffix" {
  count = var.artifact_store.create ? 1 : 0

  length  = 8
  special = false # Set to true to include special characters
  numeric = false # Set to true to include numbers
  upper   = false # Set to true to include uppercase letters
  lower   = true  # Set to true to include lowercase letters
}

module "artifacts" {
  count  = var.artifact_store.create ? 1 : 0
  source = "../s3-bucket"

  name = "${var.name}-${random_string.suffix[0].result}"
  encryption = {
    algorithm = "aws:kms"
    key       = var.artifact_store.kms_key_arn
  }
  tags = var.tags
}

locals {
  artifacts_bucket         = var.artifact_store.create ? module.artifacts[0].id : var.artifact_store.bucket_id
  artifacts_bucket_arn     = var.artifact_store.create ? module.artifacts[0].arn : var.artifact_store.bucket_arn
  artifacts_bucket_kms_key = var.artifact_store.create ? module.artifacts[0].kms_key_arn : var.artifact_store.kms_key_arn
}


####################################################################################################
####################                            Permissions                     ####################
####################################################################################################

data "aws_iam_policy_document" "assume_role" {
  count = var.iam_role == null ? 1 : 0

  statement {
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["codepipeline.amazonaws.com"]
    }

    actions = ["sts:AssumeRole"]
  }
}

resource "aws_iam_role" "codepipeline_role" {
  count = var.iam_role == null ? 1 : 0

  name               = "${var.name}-pipeline"
  assume_role_policy = data.aws_iam_policy_document.assume_role[0].json

  tags = var.tags
}

data "aws_iam_policy_document" "codepipeline_policy" {
  count = var.iam_role == null ? 1 : 0

  dynamic "statement" {
    for_each = local.artifacts_bucket != null ? [1] : []

    content {
      effect = "Allow"

      actions = [
        "s3:GetObject",
        "s3:GetObjectVersion",
        "s3:GetBucketVersioning",
        "s3:PutObjectAcl",
        "s3:PutObject",
      ]

      resources = [
        local.artifacts_bucket_arn,
        "${local.artifacts_bucket_arn}/*"
      ]
    }
  }

  dynamic "statement" {
    for_each = length(local.stage_actions) > 0 && local.stage_actions[0].provider == "CodeStarSourceConnection" ? [1] : []

    content {
      effect    = "Allow"
      actions   = ["codestar-connections:UseConnection"]
      resources = [local.stage_actions[0].configuration.ConnectionArn]
    }
  }

  # Change this? namely set this after the pipeline is made?
  statement {
    effect = "Allow"

    actions = [
      "codebuild:BatchGetBuilds",
      "codebuild:StartBuild",
    ]

    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "codepipeline_policy" {
  count = var.iam_role == null ? 1 : 0

  name   = "codepipeline_policy"
  role   = aws_iam_role.codepipeline_role[0].id
  policy = data.aws_iam_policy_document.codepipeline_policy[0].json
}

resource "aws_iam_role_policy" "supplied" {
  count = var.iam_role == null && var.permissions != null ? 1 : 0

  role   = aws_iam_role.codepipeline_role[0].id
  policy = var.permissions
}

locals {
  pipeline_role = var.iam_role != null ? var.iam_role : aws_iam_role.codepipeline_role[0].arn
}

####################################################################################################
####################                             The Builds                     ####################
####################################################################################################

locals {
  # First create a single list of every stage actions
  stage_actions = flatten([for i, v in var.stages : v.actions])
  # Then filter out what we don't care about
  # This might get messy with... state. Adding a new action will require a few state moves
  # Refactor to an object?
  builds_to_build = [for i, v in local.stage_actions : v.codebuild_project if v.codebuild_project.create == true]
}

module "build_projects" {
  count  = length(local.builds_to_build)
  source = "../code-build"

  name        = local.builds_to_build[count.index].name
  description = local.builds_to_build[count.index].description
  cache       = local.builds_to_build[count.index].cache
  source_config = {
    type      = "CODEPIPELINE"
    buildspec = local.builds_to_build[count.index].buildspec_path
  }
  environment = local.builds_to_build[count.index].environment
  vpc_config  = local.builds_to_build[count.index].vpc_config
  permissions = local.builds_to_build[count.index].permissions
  artifact_store = {
    type         = "CODEPIPELINE"
    location     = local.artifacts_bucket
    location_arn = local.artifacts_bucket_arn
    kms_key      = local.artifacts_bucket_kms_key
  }
  tags = var.tags
  # artifact_store = {
  #   type = "CODEPIPELINE"
  # }
}

####################################################################################################
####################                            The Pipeline                    ####################
####################################################################################################

resource "aws_codepipeline" "this" {
  name     = var.name
  role_arn = local.pipeline_role

  artifact_store {
    location = local.artifacts_bucket
    type     = "S3"

    encryption_key {
      id = local.artifacts_bucket_kms_key
      # Only KMS is supported currently
      type = "KMS"
    }
  }

  dynamic "stage" {
    for_each = var.stages

    content {
      name = stage.value.name

      dynamic "action" {
        for_each = stage.value.actions

        content {
          name             = action.value.name
          category         = action.value.category
          owner            = action.value.owner
          provider         = action.value.provider
          input_artifacts  = action.value.input_artifacts
          output_artifacts = action.value.output_artifacts
          version          = action.value.version

          configuration = action.value.configuration
        }
      }
    }
  }

  tags = var.tags

  depends_on = [
    module.artifacts,
    aws_iam_role.codepipeline_role,
    module.build_projects
  ]
}