data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
data "aws_partition" "current" {}

locals {
  region    = data.aws_region.current.region
  partition = data.aws_partition.current.partition
  acct      = data.aws_caller_identity.current.account_id
}

locals {
  has_input   = var.file_path != null || (var.bucket != null && var.key != null)
  item_to_sha = var.file_path != null ? var.file_path : (local.has_input ? null : archive_file.source[0].output_path)
  runtime_map = {
    "nodejs20.x" = abspath("${path.module}/starter_code/index.mjs")
    "nodejs22.x" = abspath("${path.module}/starter_code/index.mjs")
    "nodejs24.x" = abspath("${path.module}/starter_code/index.mjs")
  }
}

resource "aws_cloudwatch_log_group" "logs" {
  name = "/aws/lambda/${aws_lambda_function.function.function_name}"

  retention_in_days = var.log_retention

  tags = var.tags
}

resource "aws_iam_role" "lambda_exec" {
  count = var.role == null ? 1 : 0
  name  = var.function_name

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "lambda.amazonaws.com"
      }
      }
    ]
  })

  tags = var.tags
}

data "aws_iam_policy_document" "perms" {
  count = var.role == null ? 1 : 0

  statement {
    sid = "LogAccess"

    effect = "Allow"
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
    ]
    resources = ["arn:${local.partition}:logs:*:*:*"]
  }


  dynamic "statement" {
    for_each = var.vpc_config != null ? [1] : []

    content {
      sid = "VpcAccess"

      effect = "Allow"
      actions = [
        "ec2:CreateNetworkInterface",
        "ec2:DescribeNetworkInterfaces",
        "ec2:DeleteNetworkInterface"
      ]
      resources = ["*"]
    }
  }

  dynamic "statement" {
    for_each = length(var.secrets.arns) > 0 ? [1] : []

    content {
      sid = "SecretsAccess"

      effect = "Allow"
      actions = [
        "secretsmanager:GetSecretValue",
      ]
      resources = [var.secrets.arns]
    }
  }

  dynamic "statement" {
    for_each = length(var.secrets.arns) > 0 && length(var.secrets.kms_keys) > 0 ? [1] : []

    content {
      sid = "SecretsKmsAccess"

      effect = "Allow"
      actions = [
        "kms:Decrypt",
      ]
      resources = [var.secrets.kms_keys]
    }
  }
}

resource "aws_iam_role_policy" "perms" {
  count = var.role == null ? 1 : 0

  role   = aws_iam_role.lambda_exec[0].name
  policy = data.aws_iam_policy_document.perms[0].json
}

resource "aws_iam_role_policy" "provided_perms" {
  count = var.role == null && var.permissions != null ? 1 : 0

  role   = aws_iam_role.lambda_exec[0].name
  policy = var.permissions
}

resource "aws_iam_role_policy_attachment" "lambda_policy" {
  count      = var.role != null ? 1 : 0
  role       = aws_iam_role.lambda_exec[0].name
  policy_arn = "arn:${local.partition}:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}


resource "archive_file" "source" {
  count = local.has_input == false ? 1 : 0

  type        = "zip"
  source_file = lookup(local.runtime_map, var.runtime)
  output_path = abspath("${path.module}/output/lambda.zip")
}

resource "aws_lambda_function" "function" {
  function_name = var.function_name

  filename    = local.has_input ? var.file_path : archive_file.source[0].output_path
  code_sha256 = var.code_hash256
  s3_bucket   = var.bucket
  s3_key      = var.key

  runtime     = var.runtime
  handler     = var.handler
  timeout     = var.timeout
  memory_size = var.memory
  layers      = var.layers

  role = var.role != null ? var.role : aws_iam_role.lambda_exec[0].arn

  ephemeral_storage {
    size = var.storage
  }

  dynamic "environment" {
    for_each = var.environment_vars != null ? [1] : []
    content {
      variables = var.environment_vars
    }
  }

  dynamic "vpc_config" {
    for_each = var.vpc_config != null ? [1] : []
    content {
      subnet_ids         = var.vpc_config.subnet_ids
      security_group_ids = var.vpc_config.security_group_ids
    }
  }

  tags = var.tags

  depends_on = [
    aws_iam_role.lambda_exec,
    aws_iam_role_policy.perms,
    aws_iam_role_policy_attachment.lambda_policy
  ]
}

resource "aws_lambda_permission" "tg_perms" {
  count = length(var.tg_arns)

  statement_id  = "load-balancer-invoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.function.arn
  principal     = "elasticloadbalancing.amazonaws.com"
  source_arn    = var.tg_arns[count.index]
}

resource "aws_lb_target_group_attachment" "alb_connection" {
  count = length(var.tg_arns)

  target_group_arn = var.tg_arns[count.index]
  target_id        = aws_lambda_function.function.arn

  depends_on = [
    aws_lambda_permission.tg_perms
  ]
}

##################################################################
##################################################################
##########                Cron trigger                  ##########
##################################################################
##################################################################

resource "aws_cloudwatch_event_rule" "cron_trigger" {
  count = var.schedule != null ? 1 : 0

  name                = "${var.function_name}-cron-trigger"
  schedule_expression = var.schedule
}

resource "aws_lambda_permission" "cron_perms" {
  count = var.schedule != null ? 1 : 0

  statement_id  = "cron-invoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.function.arn
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.cron_trigger[0].arn
}

resource "aws_cloudwatch_event_target" "schedule" {
  count = var.schedule != null ? 1 : 0

  target_id = "${var.function_name}-cron-trigger"
  arn       = aws_lambda_function.function.arn
  rule      = aws_cloudwatch_event_rule.cron_trigger[0].name
  input     = var.schedule_input

  depends_on = [
    aws_lambda_permission.cron_perms
  ]
}