# 🚢 Titanic Survival API - AWS Serverless

Este projeto implementa uma API de Machine Learning para prever a probabilidade de sobrevivência de passageiros do Titanic, utilizando uma arquitetura moderna e escalável na AWS.

## 🛠️ Tecnologias Utilizadas
* **Terraform**: Infraestrutura como Código (IaC).
* **AWS Lambda**: Processamento serverless do modelo.
* **AWS API Gateway**: Exposição do endpoint REST.
* **AWS DynamoDB**: Armazenamento de predições.
* **Python (Scikit-Learn)**: Lógica de inferência e ML.

## 📐 Arquitetura
A API recebe um JSON com as características do passageiro (Classe, Sexo, Idade, etc.), processa os dados através de um modelo `RandomForest` carregado via `pickle` e persiste o resultado em uma tabela NoSQL.

## 🚀 Como Executar
1. Configure suas credenciais AWS via `aws configure`.
2. Inicialize o Terraform: `terraform init`.
3. Realize o deploy: `terraform apply -auto-approve`.
4. Teste o endpoint gerado no output utilizando o Postman.