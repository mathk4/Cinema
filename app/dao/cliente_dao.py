"""
cliente_dao.py - DAO (Data Access Object) da tabela cliente.

Um DAO e uma classe que concentra TODO o SQL de um assunto. As rotas (paginas)
nunca escrevem SQL: elas chamam os metodos do DAO. Se o banco mudar, so o DAO muda.
"""
from app.db import consultar_um, executar


class ClienteDAO:

    @staticmethod
    def criar(nome, email, senha_hash, telefone, nascimento):
        """Cadastra um cliente e devolve o id dele."""
        sql = """
            INSERT INTO cliente (nome, email, senha_hash, telefone, nascimento)
            VALUES (%s, %s, %s, %s, %s)
        """
        return executar(sql, (nome, email, senha_hash, telefone, nascimento))

    @staticmethod
    def buscar_por_email(email):
        """Usado no login. Traz o hash da senha para conferir."""
        sql = """
            SELECT id_cliente, nome, senha_hash
            FROM cliente
            WHERE email = %s
        """
        return consultar_um(sql, (email,))

    @staticmethod
    def buscar_por_id(id_cliente):
        """Usado no perfil. Nao traz o hash da senha."""
        sql = """
            SELECT id_cliente, nome, email, telefone, nascimento
            FROM cliente
            WHERE id_cliente = %s
        """
        return consultar_um(sql, (id_cliente,))

    @staticmethod
    def atualizar(id_cliente, nome, email, telefone):
        """
        Atualiza os dados do perfil. A data de nascimento NAO pode ser alterada
        aqui: o banco usa ela para barrar menores em filmes com classificacao alta.
        """
        sql = """
            UPDATE cliente
            SET nome = %s, email = %s, telefone = %s
            WHERE id_cliente = %s
        """
        executar(sql, (nome, email, telefone, id_cliente))
