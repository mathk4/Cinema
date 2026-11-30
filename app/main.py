"""
main.py - Ponto de entrada do site. Cria o aplicativo e liga as pecas.

Para rodar (na pasta cinema_site):
    uvicorn app.main:app --reload
Depois abra http://127.0.0.1:8000
"""
import os

from dotenv import load_dotenv
from fastapi import FastAPI, Request
from fastapi.staticfiles import StaticFiles
from starlette.exceptions import HTTPException as StarletteHTTPException
from starlette.middleware.sessions import SessionMiddleware

from app.routes import compra, conta, filmes
from app.web import PASTA_APP, render

load_dotenv()

app = FastAPI(title="Cinema")

# Sessao de login: cookie assinado com a SECRET_KEY do arquivo .env
app.add_middleware(SessionMiddleware, secret_key=os.getenv("SECRET_KEY", "troque-esta-chave"))

# Arquivos estaticos (CSS e JavaScript), acessiveis em /static/...
app.mount("/static", StaticFiles(directory=str(PASTA_APP / "static")), name="static")

# Cada arquivo de routes/ cuida de um grupo de paginas
app.include_router(filmes.router)
app.include_router(conta.router)
app.include_router(compra.router)


@app.exception_handler(StarletteHTTPException)
def pagina_de_erro(request: Request, erro: StarletteHTTPException):
    """Mostra uma pagina simples quando algo nao e encontrado."""
    if erro.status_code == 404:
        return render(request, "erro.html", {"texto": "Página não encontrada."}, status=404)
    return render(request, "erro.html", {"texto": "Algo deu errado."}, status=erro.status_code)
