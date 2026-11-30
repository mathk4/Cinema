from app.db import chamar_procedure, consultar, consultar_um


class SessaoDAO:

    @staticmethod
    def dias_com_sessao(id_filme):
        """Proximos dias (ate 7) em que o filme tem sessao. Alimenta a linha de dias."""
        sql = """
            SELECT DISTINCT DATE(data_hora) AS dia
            FROM sessao
            WHERE id_filme = %s AND data_hora > NOW()
            ORDER BY dia
            LIMIT 7
        """
        return consultar(sql, (id_filme,))

    @staticmethod
    def sessoes_do_dia(id_filme, dia):
        """Horarios do filme em um dia: chama a PROCEDURE sp_sessoes_do_dia."""
        return chamar_procedure("sp_sessoes_do_dia", (id_filme, dia))

    @staticmethod
    def buscar(id_sessao):
        """Dados de uma sessao (filme, sala, formato, dublado/legendado...) pela VIEW."""
        sql = """
            SELECT id_sessao, id_filme, filme, data_hora, sala, formato, audio, preco_base
            FROM vw_sessoes_filme
            WHERE id_sessao = %s
        """
        return consultar_um(sql, (id_sessao,))

    @staticmethod
    def assentos(id_sessao):
        """Mapa de cadeiras da sessao (livre/ocupado) pela VIEW vw_assentos_sessao."""
        sql = """
            SELECT id_assento, linha, coluna, status
            FROM vw_assentos_sessao
            WHERE id_sessao = %s
            ORDER BY linha, coluna
        """
        return consultar(sql, (id_sessao,))
