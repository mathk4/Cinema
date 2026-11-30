"""
filme_dao.py - DAO dos filmes (tela inicial e pagina do filme).
"""
from app.db import consultar, consultar_um


class FilmeDAO:

    @staticmethod
    def listar_em_cartaz():
        """Filmes cuja estreia ja aconteceu."""
        sql = """
            SELECT id_filme, nome, classificacao, capa
            FROM filme
            WHERE data_estreia <= CURDATE()
            ORDER BY nome
        """
        return consultar(sql)

    @staticmethod
    def listar_em_breve():
        """Filmes que ainda nao estrearam, do mais proximo ao mais distante."""
        sql = """
            SELECT id_filme, nome, classificacao, capa, data_estreia
            FROM filme
            WHERE data_estreia > CURDATE()
            ORDER BY data_estreia
        """
        return consultar(sql)

    @staticmethod
    def buscar(id_filme):
        """
        Todas as informacoes de um filme, incluindo os generos juntos em um
        texto (GROUP_CONCAT junta as linhas do N:M filme_genero em uma so).
        """
        sql = """
            SELECT f.id_filme, f.nome, f.duracao, f.classificacao, f.descricao,
                   f.capa, f.data_estreia,
                   GROUP_CONCAT(g.nome ORDER BY g.nome SEPARATOR ', ') AS generos
            FROM filme f
            LEFT JOIN filme_genero fg ON fg.id_filme = f.id_filme
            LEFT JOIN genero g        ON g.id_genero = fg.id_genero
            WHERE f.id_filme = %s
            GROUP BY f.id_filme
        """
        return consultar_um(sql, (id_filme,))
