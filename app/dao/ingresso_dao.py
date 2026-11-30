"""
ingresso_dao.py - DAO de compras e ingressos.
"""
import json

from app.db import abrir_conexao, consultar


class IngressoDAO:

    @staticmethod
    def comprar(id_cliente, id_sessao, itens):
        """
        Compra ingressos chamando a PROCEDURE sp_comprar_ingressos.
        
        """
        conexao = abrir_conexao()
        cursor = conexao.cursor()
        try:
            cursor.execute(
                "CALL sp_comprar_ingressos(%s, %s, %s, @id_compra)",
                (id_cliente, id_sessao, json.dumps(itens)),
            )
            cursor.execute("SELECT @id_compra")
            return cursor.fetchone()[0]
        finally:
            cursor.close()
            conexao.close()

    @staticmethod
    def compras_do_cliente(id_cliente):
        """Resumo de cada compra (quantidade e total) pela VIEW vw_compras_cliente."""
        sql = """
            SELECT id_compra, data_hora, qtd_ingressos, total
            FROM vw_compras_cliente
            WHERE id_cliente = %s
            ORDER BY data_hora DESC, id_compra DESC
        """
        return consultar(sql, (id_cliente,))

    @staticmethod
    def ingressos_do_cliente(id_cliente):
        """Cada ingresso comprado pelo cliente, pela VIEW vw_ingressos_cliente."""
        sql = """
            SELECT id_compra, filme, data_sessao, sala, linha, coluna, tipo, preco
            FROM vw_ingressos_cliente
            WHERE id_cliente = %s
            ORDER BY data_sessao, linha, coluna
        """
        return consultar(sql, (id_cliente,))
