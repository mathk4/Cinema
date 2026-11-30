"""
routes/compra.py - Escolha de cadeiras e compra de ingressos.
"""
from datetime import datetime

import mysql.connector
from fastapi import APIRouter, Form, HTTPException, Request
from fastapi.responses import RedirectResponse

from app.dao.ingresso_dao import IngressoDAO
from app.dao.sessao_dao import SessaoDAO
from app.web import avisar, id_do_cliente_logado, render

router = APIRouter()

MAX_INGRESSOS_POR_COMPRA = 10
TIPOS_VALIDOS = ("inteira", "meia")


def _mensagem_do_erro(erro):
    """Transforma o erro do MySQL em uma mensagem amigavel."""
    if erro.errno == 1062:
        # UNIQUE (id_sessao, id_assento): alguem comprou a mesma cadeira antes
        return "Uma das cadeiras acabou de ser vendida. Escolha outra."
    if erro.errno == 1644:
        # SIGNAL das regras do banco (menor de idade, sessao iniciada...)
        return erro.msg
    return "Não foi possível concluir a compra. Tente novamente."


@router.get("/sessao/{id_sessao}")
def escolher_cadeiras(request: Request, id_sessao: int):
    """Mapa de cadeiras: livres, ocupadas e as que o cliente selecionar."""
    if id_do_cliente_logado(request) is None:
        return RedirectResponse(f"/login?proximo=/sessao/{id_sessao}", status_code=303)

    sessao = SessaoDAO.buscar(id_sessao)
    if sessao is None:
        raise HTTPException(status_code=404)

    if sessao["data_hora"] <= datetime.now():
        avisar(request, "Esta sessão já começou.", "erro")
        return RedirectResponse(f"/filme/{sessao['id_filme']}", status_code=303)

    # agrupa as cadeiras por fileira: {"A": [A1, A2, ...], "B": [...]}
    fileiras = {}
    for assento in SessaoDAO.assentos(id_sessao):
        fileiras.setdefault(assento["linha"], []).append(assento)

    return render(request, "sessao.html", {
        "sessao": sessao,
        "fileiras": fileiras,
        "maximo": MAX_INGRESSOS_POR_COMPRA,
    })


@router.post("/sessao/{id_sessao}/comprar")
def comprar(
    request: Request,
    id_sessao: int,
    assento: list[int] = Form(default=[]),
    tipo: list[str] = Form(default=[]),
):
    """
    Recebe as cadeiras e o tipo de cada uma. O formulario manda as duas listas
    na mesma ordem (assento=5&tipo=meia&assento=6&tipo=inteira), entao
    zip() junta cada cadeira com o seu tipo.
    """
    # quem compra e SEMPRE o cliente logado (nunca um id vindo do formulario)
    id_cliente = id_do_cliente_logado(request)
    if id_cliente is None:
        return RedirectResponse(f"/login?proximo=/sessao/{id_sessao}", status_code=303)

    voltar = RedirectResponse(f"/sessao/{id_sessao}", status_code=303)

    if not assento or len(assento) != len(tipo):
        avisar(request, "Escolha pelo menos uma cadeira.", "erro")
        return voltar
    if len(assento) > MAX_INGRESSOS_POR_COMPRA:
        avisar(request, f"Máximo de {MAX_INGRESSOS_POR_COMPRA} ingressos por compra.", "erro")
        return voltar
    if any(t not in TIPOS_VALIDOS for t in tipo):
        avisar(request, "Tipo de ingresso inválido.", "erro")
        return voltar

    itens = [{"assento": a, "tipo": t} for a, t in zip(assento, tipo)]

    try:
        IngressoDAO.comprar(id_cliente, id_sessao, itens)
    except mysql.connector.Error as e:
        # a procedure ja desfez tudo (ROLLBACK); so avisamos o cliente
        avisar(request, _mensagem_do_erro(e), "erro")
        return voltar

    avisar(request, "Compra realizada com sucesso! Seus ingressos estão abaixo.")
    return RedirectResponse("/perfil", status_code=303)
