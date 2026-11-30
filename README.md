# Site do Cinema (FastAPI + MySQL)

## Descrição
Sistema de venda de ingressos de cinema, desenvolvido como trabalho acadêmico da disciplina de Banco de Dados. O foco do projeto é o banco de dados (MySQL): modelagem, normalização, procedures, triggers, views, índices e transações. O site em Python serve para mostrar o banco funcionando de verdade.

Funcionalidades: cadastro e login, filmes em cartaz e em breve, horários por dia (2D, 3D, IMAX, dublado ou legendado), escolha de cadeiras em um mapa da sala, compra de ingressos (inteira ou meia) e perfil com o histórico de compras.

Tecnologias: MySQL 8, Python, FastAPI, HTML e CSS.

⚠️ Projeto sem fins comerciais. Os filmes, sinopses e capas são usados apenas como dados de exemplo e pertencem aos seus respectivos detentores de direitos. Nenhuma compra é real.

## Como rodar

1. **Crie o banco**: execute o seu `docsDB/Criação do banco.sql` no MySQL (ele recria o banco do zero).
2. **Instale as bibliotecas** (de preferência em um ambiente virtual):
   ```
   python -m venv venv
   venv\Scripts\activate          (Windows)   |   source venv/bin/activate   (Linux/Mac)
   pip install -r requirements.txt
   ```
3. **Configure o banco**: copie `.env.example` para `.env` e coloque a sua senha do MySQL.
4. **Rode o site** (dentro da pasta `cinema_site`):
   ```
   uvicorn app.main:app --reload
   ```
5. Abra http://127.0.0.1:8000


## Mapa do projeto

| Arquivo | O que faz |
|---|---|
| `app/main.py` | Cria o site, liga login (sessão), CSS e as rotas |
| `app/db.py` | Conexão com o MySQL (pool) e funções `consultar` / `executar` |
| `app/dao/` | **Todo o SQL do site.** Um arquivo por assunto (cliente, filme, sessão, ingresso) |
| `app/routes/` | As páginas: `filmes.py` (início e filme), `conta.py` (cadastro, login, perfil), `compra.py` (cadeiras e compra) |
| `app/templates/` | O HTML de cada página |
| `app/static/` | `style.css` (visual) e `assentos.js` (mapa de cadeiras) |
| `app/web.py` | Ferramentas comuns: montar página, avisos, formatação de datas e dinheiro |
| `app/seguranca.py` | Hash de senha (bcrypt) |
| `docsDB/..` | Possui a criação do banco de dados bem como o modelo conceitual e relacional |

**Regra de ouro:** as rotas nunca escrevem SQL; elas chamam os DAOs.


## Conexão aplicação-BD

- **Driver:** `mysql-connector-python`, com pool de conexões (`app/db.py`).
- **Consulta parametrizada:** todo SQL usa `%s` e os valores vão separados
  (exemplo: `ClienteDAO.buscar_por_email`). Isso impede SQL injection.
- **Padrão DAO:** `app/dao/`. As rotas só chamam métodos como `FilmeDAO.listar_em_cartaz()`.