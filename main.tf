terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    # Provider que busca automaticamente o ARN mais recente do Klayers
    klayers = {
      source  = "ldcorentin/klayer"
      version = "~> 1.0.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

# 1. Empacota a pasta lambda
data "archive_file" "lambda_zip" {
  type        = "zip"
  source_dir  = "${path.module}/lambda"
  output_path = "${path.module}/lambda.zip"
}

# 3. Perfil de segurança para a Lambda assumir
resource "aws_iam_role" "lambda_role" {
  name = "lambda-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [{
      Action = "sts:AssumeRole",
      Effect = "Allow",
      Principal = {
        Service = "lambda.amazonaws.com"
      }
    }]
  })
}

# 5. Criação da Função Lambda
# 5. Criação da Função Lambda
resource "aws_lambda_function" "lambda" {
  function_name = "api-sobreviventes"
  runtime       = "python3.9" # Alterado para 3.9 para bater com a Layer
  handler       = "lambda_function.lambda_handler"
  
  memory_size = 512
  timeout     = 30

  filename         = data.archive_file.lambda_zip.output_path
  source_code_hash = data.archive_file.lambda_zip.output_base64sha256
  role             = aws_iam_role.lambda_role.arn

  # MUDANÇA: Usando a ARN fixa oficial da AWS para Scikit-learn
  layers = ["arn:aws:lambda:us-east-1:336392948345:layer:AWSSDKPandas-Python39:20"]

  depends_on = [aws_iam_role.lambda_role]
} 

# 6. Banco de dados DynamoDB
resource "aws_dynamodb_table" "sobreviventes_db" {
  name         = "sobreviventes-titanic"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "PassengerId"

  attribute {
    name = "PassengerId"
    type = "S"
  }
}

# 7. Políticas de Permissão (Logs + DynamoDB)
resource "aws_iam_role_policy" "lambda_dynamo_policy" {
  name = "lambda_dynamo_policy"
  role = aws_iam_role.lambda_role.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = [
          "dynamodb:PutItem",
          "dynamodb:GetItem",
          "dynamodb:Scan",
          "dynamodb:DeleteItem"
        ],
        Effect   = "Allow",
        Resource = aws_dynamodb_table.sobreviventes_db.arn
      },
      {
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ],
        Effect   = "Allow",
        Resource = "arn:aws:logs:*:*:*"
      }
    ]
  })
}

# 8. Criação da API Rest importando o openapi.yaml
resource "aws_api_gateway_rest_api" "titanic_api" {
  name = "TitanicSurvivalAPI"
  body = templatefile("openapi.yaml", {
    lambda_arn = aws_lambda_function.lambda.invoke_arn
  })

  depends_on = [aws_lambda_function.lambda]
}

# 9. Deployment da API
resource "aws_api_gateway_deployment" "deployment" {
  rest_api_id = aws_api_gateway_rest_api.titanic_api.id

  triggers = {
    redeployment = sha1(jsonencode(aws_api_gateway_rest_api.titanic_api.body))
  }

  lifecycle {
    create_before_destroy = true
  }

  depends_on = [aws_api_gateway_rest_api.titanic_api]
}

# 10. Estágio (Ambiente) de Produção
resource "aws_api_gateway_stage" "prod" {
  deployment_id = aws_api_gateway_deployment.deployment.id
  rest_api_id   = aws_api_gateway_rest_api.titanic_api.id
  stage_name    = "prod"

  depends_on = [aws_api_gateway_deployment.deployment]
}

# 11. Permissão do API Gateway invocar a Lambda
resource "aws_lambda_permission" "apigw_lambda" {
  statement_id  = "AllowExecutionFromAPIGateway"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.lambda.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.titanic_api.execution_arn}/*/*"

  depends_on = [aws_api_gateway_rest_api.titanic_api]
}

# 12. Outputs
output "api_url" {
  value       = "${aws_api_gateway_stage.prod.invoke_url}/sobreviventes"
  description = "URL para testar o POST e GET (Lista)"
}

output "api_url_com_id" {
  value       = "${aws_api_gateway_stage.prod.invoke_url}/sobreviventes/{id}"
  description = "Formato para testar o GET por ID e DELETE"
}


