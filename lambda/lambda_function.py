import sklearn  # Adicione esta linha aqui!
import json
import pickle
import boto3
import uuid
import os
from decimal import Decimal

# Configuração global
dynamodb = boto3.resource('dynamodb')
table = dynamodb.Table('sobreviventes-titanic')

# Caminho para o modelo conforme sua estrutura
model_path = os.path.join(os.path.dirname(__file__), 'modelo', 'model.pkl')

def lambda_handler(event, context):
    method = event.get('httpMethod')
    path_params = event.get('pathParameters') or {}
    
    try:
        # --- ROTA: POST /sobreviventes (Predição e Cadastro) ---
        if method == 'POST':
            with open(model_path, 'rb') as f:
                model = pickle.load(f)
            
            body = json.loads(event['body'])
            features = body['features']
            passenger_id = str(uuid.uuid4())
            
            # Cálculo da probabilidade
            prediction = model.predict_proba([features])[0][1]
            
            # O DynamoDB não aceita float puro, convertemos para Decimal ou String
            table.put_item(Item={
                'PassengerId': passenger_id,
                'probabilidade': Decimal(str(prediction)),
                'caracteristicas': json.loads(json.dumps(features), parse_float=Decimal)
            })
            
            return respond(200, {'id': passenger_id, 'probabilidade': float(prediction)})

        # --- ROTA: GET /sobreviventes (Listar todos) ---
        elif method == 'GET' and not path_params.get('id'):
            response = table.scan()
            return respond(200, response.get('Items', []))

        # --- ROTA: GET /sobreviventes/{id} (Buscar um) ---
        elif method == 'GET' and path_params.get('id'):
            pid = path_params['id']
            response = table.get_item(Key={'PassengerId': pid})
            item = response.get('Item')
            if not item:
                return respond(404, {'error': 'Passageiro não encontrado'})
            return respond(200, item)

        # --- ROTA: DELETE /sobreviventes/{id} (Remover) ---
        elif method == 'DELETE':
            pid = path_params.get('id')
            table.delete_item(Key={'PassengerId': pid})
            return respond(200, {'message': f'ID {pid} removido com sucesso'})

        return respond(405, {'error': 'Método não permitido'})

    except Exception as e:
        return respond(500, {'error': str(e)})

# Função auxiliar para formatar a resposta JSON
def respond(status, data):
    return {
        'statusCode': status,
        'headers': {'Content-Type': 'application/json'},
        'body': json.dumps(data, default=str) # default=str resolve problemas com Decimal
    }