from pathlib import Path

from fastapi import Request
from fastapi.templating import Jinja2Templates

PASTA_APP = Path(__file__).parent
templates = Jinja2Templates(directory=str(PASTA_APP / "templates"))

# ---------- filtros de formatacao (usados assim no HTML: {{ valor|dinheiro }}) ----------
DIAS_SEMANA = ["Seg", "Ter", "Qua", "Qui", "Sex", "Sáb", "Dom"]


def dia_curto(dia):
    return f"{DIAS_SEMANA[dia.weekday()]} {dia.strftime('%d/%m')}"      


def hora(data_hora):
    return data_hora.strftime("%H:%M")                                 


def data_hora_br(data_hora):
    return data_hora.strftime("%d/%m/%Y %H:%M")                         


def data_br(data):
    return data.strftime("%d/%m/%Y")                                   


def dinheiro(valor):
    return "R$ " + f"{valor:.2f}".replace(".", ",")                    


def duracao(minutos):
    return f"{minutos // 60}h{minutos % 60:02d}min"                    


templates.env.filters["dia_curto"] = dia_curto
templates.env.filters["hora"] = hora
templates.env.filters["data_hora_br"] = data_hora_br
templates.env.filters["data_br"] = data_br
templates.env.filters["dinheiro"] = dinheiro
templates.env.filters["duracao"] = duracao


# ---------- funcoes usadas pelas rotas ----------
def render(request: Request, nome_template, contexto=None, status=200):
    """
    Gera a pagina. Todo template recebe automaticamente:
      usuario  -> nome de quem esta logado (ou None)
      mensagem -> aviso deixado por avisar() (aparece uma unica vez)
    """
    contexto = dict(contexto or {})
    contexto["usuario"] = request.session.get("nome")
    contexto["mensagem"] = request.session.pop("mensagem", None)
    return templates.TemplateResponse(request, nome_template, contexto, status_code=status)


def avisar(request: Request, texto, tipo="ok"):
    """tipo: 'ok' (verde) ou 'erro' (vermelho). Aparece na proxima pagina aberta."""
    request.session["mensagem"] = {"texto": texto, "tipo": tipo}


def id_do_cliente_logado(request: Request):
    return request.session.get("id_cliente")


def caminho_seguro(caminho):
    """So aceita caminhos internos do site (evita redirecionar o usuario para sites de fora)."""
    if caminho and caminho.startswith("/") and not caminho.startswith("//"):
        return caminho
    return "/"
