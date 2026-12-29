"""Testes do motor. Execute com: python3 -B -m unittest discover -s tests"""

import importlib.machinery
import importlib.util
import json
import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.dont_write_bytecode = True
CAMINHO = str(Path(__file__).resolve().parent.parent / "bin" / "tarefas")
carregador = importlib.machinery.SourceFileLoader("tarefas", CAMINHO)
motor = importlib.util.module_from_spec(importlib.util.spec_from_loader("tarefas", carregador))
carregador.exec_module(motor)


class TestaMotor(unittest.TestCase):
    """Cada teste usa vaults descartáveis em uma pasta temporária."""

    def setUp(self):
        temporaria = tempfile.TemporaryDirectory()
        self.addCleanup(temporaria.cleanup)
        self.base = Path(temporaria.name)
        self.raiz = self.base / "vaults"
        for nome in ("Alfa", "Beta"):
            (self.raiz / nome / ".obsidian").mkdir(parents=True)
        ambiente = {"XDG_STATE_HOME": str(self.base / "estado"), "XDG_CONFIG_HOME": str(self.base / "config")}
        remendo = mock.patch.dict(os.environ, ambiente)
        remendo.start()
        self.addCleanup(remendo.stop)
        self.motor = motor.Motor(self.raiz, "Tarefas.md")
        self.arquivo = self.raiz / "Alfa" / "Tarefas.md"

    def alfa(self):
        """@return estado do vault Alfa"""
        return self.motor.estado()[0]

    def chave(self, texto):
        """
        @param texto descrição da atividade
        @return identificador dela no vault Alfa
        """
        return next(t["chave"] for t in self.alfa()["tarefas"] if t["texto"] == texto)

    def arquivo_do_dia(self):
        """@return caminho do único arquivo em .done"""
        return next((self.raiz / "Alfa" / ".done").iterdir())

    def test_vault_sem_arquivo_aparece_vazio(self):
        self.assertEqual([(d["nome"], d["emAndamento"], d["tarefas"]) for d in self.motor.estado()], [("Alfa", 0, []), ("Beta", 0, [])])

    def test_adicionar_cria_o_arquivo_em_andamento(self):
        self.motor.adicionar("alfa", "Ler [[Nota]]\nhoje")
        self.assertEqual(self.arquivo.read_text(), "- [ ] Ler [[Nota]] hoje\n")
        self.assertEqual(self.alfa()["emAndamento"], 1)

    def test_adicionar_preserva_o_resto(self):
        self.arquivo.write_text("# Título\r\n\r\n- [ ] a\r\n\r\nrodapé")
        self.motor.adicionar("Alfa", "b")
        self.assertEqual(self.arquivo.read_bytes().decode(), "# Título\r\n\r\n- [ ] a\r\n- [ ] b\n\r\nrodapé\n")

    def test_ignora_codigo_e_frontmatter(self):
        self.arquivo.write_text("---\n- [ ] x\n---\n```\n- [ ] y\n```\n- [ ] z\n")
        self.assertEqual([t["texto"] for t in self.alfa()["tarefas"]], ["z"])

    def test_marcar_e_reabrir_linhas_iguais(self):
        self.arquivo.write_text("- [ ] a\n- [ ] a\n")
        segunda = self.alfa()["tarefas"][1]["chave"]
        self.motor.marcar("Alfa", "Tarefas.md", segunda, True)
        self.assertEqual(self.arquivo.read_text(), "- [ ] a\n- [x] a\n")
        self.motor.marcar("Alfa", "Tarefas.md", self.alfa()["tarefas"][1]["chave"], False)
        self.assertEqual(self.arquivo.read_text(), "- [ ] a\n- [ ] a\n")

    def test_edicao_externa_e_mantida(self):
        self.arquivo.write_text("- [ ] a\n- [ ] b\n")
        chave = self.chave("b")
        self.arquivo.write_text("- [ ] nova\n- [ ] a\n- [ ] b\n")
        self.motor.marcar("Alfa", "Tarefas.md", chave, True)
        self.assertEqual(self.arquivo.read_text(), "- [ ] nova\n- [ ] a\n- [x] b\n")

    def test_edicao_no_meio_da_escrita_recomeca(self):
        self.arquivo.write_text("- [ ] a\n")
        original = motor.tempfile.mkstemp
        pendente = [True]

        def edita(*args, **kwargs):
            """Simula outro programa salvando o arquivo durante a operação."""
            if pendente.pop() if pendente else False:
                self.arquivo.write_text("- [ ] a\n- [ ] do obsidian\n")
            return original(*args, **kwargs)

        with mock.patch.object(motor.tempfile, "mkstemp", edita):
            self.motor.marcar("Alfa", "Tarefas.md", self.chave("a"), True)
        self.assertEqual(self.arquivo.read_text(), "- [x] a\n- [ ] do obsidian\n")

    def test_tarefa_apagada_fora_nao_altera_nada(self):
        self.arquivo.write_text("- [ ] a\n")
        chave = self.chave("a")
        self.arquivo.write_text("- [ ] outra\n")
        with self.assertRaises(motor.Falha):
            self.motor.marcar("Alfa", "Tarefas.md", chave, True)
        self.assertEqual(self.arquivo.read_text(), "- [ ] outra\n")

    def test_limpar_acrescenta_sem_substituir(self):
        self.arquivo.write_text("- [x] a\n- [ ] b\n")
        self.assertEqual(self.alfa()["concluidas"], 0)
        self.assertEqual(self.motor.limpar(), 1)
        self.motor.marcar("Alfa", "Tarefas.md", self.chave("b"), True)
        self.assertEqual(self.alfa()["concluidas"], 1)
        self.assertEqual(self.motor.limpar("Alfa"), 1)
        self.assertRegex(self.arquivo_do_dia().name, r"^\d{2}-\d{2}-\d{4}\.md$")
        self.assertEqual(self.arquivo_do_dia().read_text(), "- [x] a\n- [x] b\n")
        self.assertEqual(self.arquivo.read_text(), "")
        self.assertEqual(self.alfa()["concluidas"], 2)
        self.assertEqual(self.motor.limpar(), 0)

    def test_limpar_leva_filhos_e_poupa_pai_com_filho_aberto(self):
        self.arquivo.write_text("- [x] pai\n\t- [x] filho\n\tnota\n- [x] outro\n  - [ ] aberto\n  - [x] feito\n")
        self.assertEqual(self.motor.limpar(), 3)
        self.assertEqual(self.arquivo.read_text(), "- [x] outro\n  - [ ] aberto\n")
        self.assertEqual(self.arquivo_do_dia().read_text(), "- [x] pai\n\t- [x] filho\n\tnota\n- [x] feito\n")

    def test_falha_no_meio_da_limpeza_nao_perde_nada(self):
        self.arquivo.write_text("- [x] a\n")
        original = os.replace
        chamadas = []

        def falha_na_segunda(origem, destino):
            """Interrompe entre gravar o destino e a origem."""
            chamadas.append(destino)
            if len(chamadas) == 2:
                raise OSError("sem espaço")
            original(origem, destino)

        with mock.patch.object(motor.os, "replace", falha_na_segunda), self.assertRaises(OSError):
            self.motor.limpar()
        self.assertEqual(self.arquivo.read_text(), "- [x] a\n")
        self.assertEqual(self.arquivo_do_dia().read_text(), "- [x] a\n")
        self.assertEqual([p.name for p in self.raiz.rglob("*.tmp")], [])

    def test_restaurar_volta_em_andamento(self):
        self.arquivo.write_text("- [x] a\n- [x] b\n")
        self.motor.limpar()
        item = self.alfa()["dias"][0]["itens"][0]
        self.motor.restaurar("Alfa", item["arquivo"], item["chave"])
        self.assertEqual(self.arquivo.read_text(), "- [ ] a\n")
        self.assertEqual(self.alfa()["concluidas"], 1)
        item = self.alfa()["dias"][0]["itens"][0]
        self.motor.restaurar("Alfa", item["arquivo"], item["chave"])
        self.assertEqual(list((self.raiz / "Alfa" / ".done").iterdir()), [])

    def test_dias_do_mais_novo_ao_mais_antigo(self):
        pasta = self.raiz / "Alfa" / ".done"
        pasta.mkdir()
        for dia in ("31-01-2026", "01-02-2026", "15-12-2025"):
            (pasta / f"{dia}.md").write_text(f"- [x] {dia}\n")
        self.assertEqual([d["dia"] for d in self.alfa()["dias"]], ["01 02 2026", "31 01 2026", "15 12 2025"])

    def test_mover(self):
        self.arquivo.write_text("- [ ] a\n  - [ ] a1\n- [ ] b\n- [ ] c")
        self.motor.mover("Alfa", "Tarefas.md", self.chave("a"), "")
        self.assertEqual(self.arquivo.read_text(), "- [ ] b\n- [ ] c\n- [ ] a\n  - [ ] a1\n")
        self.motor.mover("Alfa", "Tarefas.md", self.chave("a"), self.chave("c"))
        self.assertEqual(self.arquivo.read_text(), "- [ ] b\n- [ ] a\n  - [ ] a1\n- [ ] c\n")

    def test_areas(self):
        for area, texto in (("Zelo", "- [x] z\n"), ("Água", ""), ("Notas", None)):
            (self.raiz / "Alfa" / area).mkdir()
            if texto is not None:
                (self.raiz / "Alfa" / area / "Tarefas.md").write_text(texto)
        self.motor.adicionar("alfa/agua", "a")
        self.motor.adicionar("Alfa", "geral")
        self.assertEqual([(a["nome"], a["emAndamento"]) for a in self.alfa()["areas"]], [("Água", 1), ("Zelo", 0)])
        self.assertEqual([(t["area"], t["texto"]) for t in self.alfa()["tarefas"]], [("", "geral"), ("Zelo", "z"), ("Água", "a")])
        self.assertEqual(self.alfa()["emAndamento"], 2)
        self.motor.marcar("Alfa", "Tarefas.md", self.chave("geral"), True)
        self.assertEqual(self.motor.limpar("Alfa/Zelo"), 1)
        self.assertEqual(self.motor.limpar(), 1)
        self.assertTrue((self.raiz / "Alfa" / "Zelo" / ".done").is_dir())
        self.assertEqual([i["area"] for i in self.alfa()["dias"][0]["itens"]].count("Zelo"), 1)
        self.assertEqual([a["concluidas"] for a in self.alfa()["areas"]], [0, 1])
        self.motor.adicionar("Alfa/Notas", "nova")
        self.assertEqual((self.raiz / "Alfa" / "Notas" / "Tarefas.md").read_text(), "- [ ] nova\n")
        with self.assertRaises(motor.Falha) as erro:
            self.motor.adicionar("Alfa/Inexistente", "x")
        self.assertEqual(erro.exception.codigo, "area_desconhecida")

    def test_concluidas_sobrevivem_sem_o_arquivo_de_origem(self):
        pasta = self.raiz / "Alfa" / "Zelo" / ".done"
        pasta.mkdir(parents=True)
        (pasta / "01-02-2026.md").write_text("- [x] z\n")
        item = self.alfa()["dias"][0]["itens"][0]
        self.motor.restaurar("Alfa", item["arquivo"], item["chave"])
        self.assertEqual((self.raiz / "Alfa" / "Zelo" / "Tarefas.md").read_text(), "- [ ] z\n")

    def test_busca_recursiva_e_por_vault(self):
        fundo = self.raiz / "Alfa" / "x" / "y"
        fundo.mkdir(parents=True)
        (fundo / "Tarefas.md").write_text("- [x] funda\n")
        self.arquivo.write_text("- [ ] rasa\n")
        self.assertEqual([t["arquivo"] for t in self.alfa()["tarefas"]], ["Tarefas.md", "x/y/Tarefas.md"])
        self.motor.limpar()
        self.assertTrue((fundo / ".done").is_dir())

    def test_pasta_pode_ser_um_vault_so(self):
        self.arquivo.write_text("- [ ] a\n")
        unico = motor.Motor(self.raiz / "Alfa", "Tarefas").estado()
        self.assertEqual([(d["nome"], d["emAndamento"]) for d in unico], [("Alfa", 1)])

    def test_links(self):
        (self.raiz / "Alfa" / "Ideias").mkdir()
        (self.raiz / "Alfa" / "Ideias" / "Minha nota.md").write_text("")
        self.assertEqual(self.motor.notas("Alfa"), ["Minha nota"])
        self.assertEqual(self.motor.endereco("Alfa", "minha nota#Um & dois"), "obsidian://open?vault=Alfa&file=Ideias%2FMinha%20nota.md%23Um%20%26%20dois")
        self.assertEqual(self.motor.endereco("Alfa", "Inédita"), "obsidian://new?vault=Alfa&file=In%C3%A9dita")
        with self.assertRaises(motor.Falha):
            self.motor.endereco("Alfa", "../fora")

    def test_vault_desconhecido_pelo_obsidian(self):
        pasta = self.base / "config" / "obsidian"
        pasta.mkdir(parents=True)
        (pasta / "obsidian.json").write_text(json.dumps({"vaults": {"abc": {"path": str(self.raiz / "Alfa")}}}))
        self.assertIn("vault=abc", self.motor.endereco("Alfa", "Nota"))
        with self.assertRaises(motor.Falha) as erro:
            self.motor.endereco("Beta", "Nota")
        self.assertEqual(erro.exception.codigo, "vault_fora_do_obsidian")

    def comando(self, *argumentos):
        """
        Executa a linha de comando sobre os vaults de teste, sem notificar de verdade.

        @param argumentos comando e seus argumentos
        @return tupla (código de saída, comandos de notificação enviados)
        """
        with mock.patch.object(motor.subprocess, "run") as enviado, mock.patch("builtins.print"):
            codigo = motor.principal(["--pasta", str(self.raiz), "--arquivo", "Tarefas.md", *argumentos])
        return codigo, [chamada.args[0] for chamada in enviado.call_args_list]

    def test_aviso_com_botao_de_concluir(self):
        self.arquivo.write_text("- [x] igual\n- [ ] igual\n- [ ] ver [[N|<b>nota]]\n")
        codigo, enviados = self.comando("avisar", "alfa", "ver [[N|<b>nota]]")
        self.assertEqual((codigo, len(enviados)), (0, 1))
        self.assertIn("Alfa: ver &lt;b&gt;nota", enviados[0])
        self.assertIn("--sticky", enviados[0])
        dados = enviados[0][enviados[0].index("--with") + 1 :]
        self.assertEqual(self.comando("concluir-avisada", *dados), (0, []))
        self.assertTrue(self.arquivo.read_text().endswith("- [x] ver [[N|<b>nota]]\n"))
        codigo, enviados = self.comando("concluir-avisada", *dados)
        self.assertEqual((codigo, len(enviados)), (1, 1))
        self.assertNotIn("--action", enviados[0])

    def test_aviso_de_atividade_inexistente_nao_notifica(self):
        self.arquivo.write_text("- [x] feita\n")
        self.assertEqual(self.comando("avisar", "Alfa", "feita"), (1, []))

    def test_configuracao_pendente(self):
        for pasta, arquivo in (("", "Tarefas.md"), (self.raiz, " ")):
            with self.assertRaises(motor.Falha) as erro:
                motor.Motor(pasta, arquivo)
            self.assertEqual(erro.exception.codigo, "configuracao_pendente")

    def test_arquivo_fora_da_lista_e_recusado(self):
        with self.assertRaises(motor.Falha):
            self.motor.marcar("Alfa", "../Beta/Tarefas.md", "x", True)


if __name__ == "__main__":
    unittest.main()
