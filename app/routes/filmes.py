"""
routes/filmes.py - Paginas de filmes: tela inicial e pagina de um filme.
"""
from datetime import date, datetime

from fastapi import APIRouter, HTTPException, Request

from app.dao.filme_dao import FilmeDAO
from app.dao.sessao_dao import SessaoDAO
from app.web import render

router = APIRouter()


@router.get("/")
def tela_inicial(request: Request):
    """Filmes em cartaz e filmes em breve."""
    return render(request, "home.html", {
        "em_cartaz": FilmeDAO.listar_em_cartaz(),
        "em_breve": FilmeDAO.listar_em_breve(),
    })


@router.get("/filme/{id_filme}")
def pagina_do_filme(request: Request, id_filme: int, dia: date | None = None):
    """
    Informacoes do filme + linha de dias + horarios do dia escolhido.
    O dia vem na URL: /filme/1?dia=2026-11-28
    """
    filme = FilmeDAO.buscar(id_filme)
    if filme is None:
        raise HTTPException(status_code=404)

    # dias em que existe sessao (cada um vira um botao na linha de dias)
    dias = [linha["dia"] for linha in SessaoDAO.dias_com_sessao(id_filme)]

    # se a URL nao trouxe um dia valido, usa o primeiro dia com sessao
    if dia not in dias:
        dia = dias[0] if dias else None

    sessoes = []
    if dia is not None:
        todas = SessaoDAO.sessoes_do_dia(id_filme, dia)
        # esconde horarios que ja passaram (hoje de manha, por exemplo)
        sessoes = [s for s in todas if s["data_hora"] > datetime.now()]

    return render(request, "filme.html", {
        "filme": filme,
        "dias": dias,
        "dia": dia,
        "sessoes": sessoes,
    })
