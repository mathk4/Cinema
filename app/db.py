import os

from dotenv import load_dotenv
from mysql.connector import pooling

load_dotenv() 

_pool = pooling.MySQLConnectionPool(
    pool_name="cinema_pool",
    pool_size=5,
    host=os.getenv("DB_HOST"),
    port=int(os.getenv("DB_PORT")),
    user=os.getenv("DB_USER"),
    password=os.getenv("DB_PASSWORD"),
    database=os.getenv("DB_NAME"),
    charset="utf8mb4",
    autocommit=True,
)


def abrir_conexao():
    """Pega uma conexao do pool. Chamar .close() devolve ela ao pool."""
    return _pool.get_connection()


def consultar(sql, params=()):
    """Roda um SELECT e devolve uma lista de dicionarios (um por linha)."""
    conexao = abrir_conexao()
    cursor = conexao.cursor(dictionary=True)
    try:
        cursor.execute(sql, params)
        return cursor.fetchall()
    finally:
        cursor.close()
        conexao.close()


def consultar_um(sql, params=()):
    """Roda um SELECT e devolve so a primeira linha (ou None se nao houver)."""
    linhas = consultar(sql, params)
    return linhas[0] if linhas else None


def executar(sql, params=()):
    """Roda INSERT/UPDATE/DELETE. Devolve o id gerado (util nos INSERT)."""
    conexao = abrir_conexao()
    cursor = conexao.cursor()
    try:
        cursor.execute(sql, params)
        return cursor.lastrowid
    finally:
        cursor.close()
        conexao.close()


def chamar_procedure(nome, args=()):
    """
    Chama uma stored procedure que devolve linhas (como sp_sessoes_do_dia)
    e devolve essas linhas como lista de dicionarios.
    """
    conexao = abrir_conexao()
    cursor = conexao.cursor()
    try:
        cursor.callproc(nome, args)
        linhas = []
        for resultado in cursor.stored_results():
            colunas = resultado.column_names
            for linha in resultado.fetchall():
                linhas.append(dict(zip(colunas, linha)))
        return linhas
    finally:
        cursor.close()
        conexao.close()
