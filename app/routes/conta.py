"""
routes/conta.py - Cadastro, login, logout e perfil do cliente.

O login funciona com SESSAO: depois de entrar, guardamos o id do cliente em um
cookie assinado (so o servidor consegue criar/alterar). As rotas protegidas
olham esse cookie para saber quem esta logado.
"""
from datetime import date

import mysql.connector
from fastapi import APIRouter, Form, Request
from fastapi.responses import RedirectResponse

from app.dao.cliente_dao import ClienteDAO
from app.dao.ingresso_dao import IngressoDAO
from app.seguranca import conferir_senha, gerar_hash
from app.web import avisar, caminho_seguro, id_do_cliente_logado, render

router = APIRouter()


def _entrar(request: Request, id_cliente, nome):
    """Marca o cliente como logado."""
    request.session["id_cliente"] = id_cliente
    request.session["nome"] = nome


# ---------------------------------------------------------------- cadastro
@router.get("/cadastro")
def pagina_cadastro(request: Request):
    return render(request, "cadastro.html", {"form": {}})


@router.post("/cadastro")
def cadastrar(
    request: Request,
    nome: str = Form(...),
    email: str = Form(...),
    senha: str = Form(...),
    telefone: str = Form(""),
    nascimento: date = Form(...),
):
    nome = nome.strip()
    email = email.strip().lower()
    telefone = telefone.strip() or None
    form = {"nome": nome, "email": email, "telefone": telefone or "", "nascimento": nascimento}

    erro = None
    if len(senha) < 6 or len(senha) > 50:
        erro = "A senha deve ter entre 6 e 50 caracteres."
    elif nascimento >= date.today():
        erro = "Data de nascimento inválida."

    if erro is None:
        try:
            id_cliente = ClienteDAO.criar(nome, email, gerar_hash(senha), telefone, nascimento)
        except mysql.connector.Error as e:
            # 1062 = valor duplicado (a coluna email e UNIQUE)
            erro = "Este e-mail já está cadastrado." if e.errno == 1062 else "Dados inválidos. Confira os campos."

    if erro:
        return render(request, "cadastro.html", {"form": form, "erro": erro}, status=400)

    _entrar(request, id_cliente, nome)
    avisar(request, "Conta criada com sucesso! Bem-vindo(a).")
    return RedirectResponse("/", status_code=303)


# ------------------------------------------------------------------- login
@router.get("/login")
def pagina_login(request: Request, proximo: str = "/"):
    return render(request, "login.html", {"proximo": caminho_seguro(proximo)})


@router.post("/login")
def entrar(request: Request, email: str = Form(...), senha: str = Form(...), proximo: str = Form("/")):
    proximo = caminho_seguro(proximo)
    cliente = ClienteDAO.buscar_por_email(email.strip().lower())

    if cliente is None or not conferir_senha(senha, cliente["senha_hash"]):
        return render(request, "login.html",
                      {"proximo": proximo, "erro": "E-mail ou senha incorretos."}, status=401)

    _entrar(request, cliente["id_cliente"], cliente["nome"])
    return RedirectResponse(proximo, status_code=303)


@router.get("/sair")
def sair(request: Request):
    request.session.clear()
    return RedirectResponse("/", status_code=303)


# ------------------------------------------------------------------ perfil
@router.get("/perfil")
def pagina_perfil(request: Request):
    id_cliente = id_do_cliente_logado(request)
    if id_cliente is None:
        return RedirectResponse("/login?proximo=/perfil", status_code=303)

    cliente = ClienteDAO.buscar_por_id(id_cliente)
    compras = IngressoDAO.compras_do_cliente(id_cliente)
    ingressos = IngressoDAO.ingressos_do_cliente(id_cliente)

    # coloca cada ingresso dentro da sua compra
    for compra in compras:
        compra["ingressos"] = [i for i in ingressos if i["id_compra"] == compra["id_compra"]]

    return render(request, "perfil.html", {"cliente": cliente, "compras": compras})


@router.post("/perfil")
def atualizar_perfil(
    request: Request,
    nome: str = Form(...),
    email: str = Form(...),
    telefone: str = Form(""),
):
    id_cliente = id_do_cliente_logado(request)
    if id_cliente is None:
        return RedirectResponse("/login?proximo=/perfil", status_code=303)

    nome = nome.strip()
    email = email.strip().lower()
    telefone = telefone.strip() or None

    try:
        ClienteDAO.atualizar(id_cliente, nome, email, telefone)
    except mysql.connector.Error as e:
        texto = "Este e-mail já está em uso." if e.errno == 1062 else "Dados inválidos. Confira os campos."
        avisar(request, texto, "erro")
    else:
        request.session["nome"] = nome
        avisar(request, "Dados atualizados!")

    return RedirectResponse("/perfil", status_code=303)
