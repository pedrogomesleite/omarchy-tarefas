import QtQuick
import Quickshell
import Quickshell.Io
import "Modelo.js" as Modelo

/**
 * Estado das atividades e ponte com o motor em `bin/tarefas`.
 *
 * Os comandos passam por uma fila e cada resposta traz o estado inteiro. O
 * inotify avisa sobre mudanças feitas por fora: Obsidian, git ou outro programa.
 */
Item {
  id: dados

  /** Pasta configurada, com um vault ou vários. */
  property string pasta: ""
  /** Nome configurado dos arquivos de atividades. */
  property string arquivo: ""
  /** Enquanto verdadeiro, novos estados esperam, para não trocar a lista sob o mouse. */
  property bool segura: false

  /** Vaults com suas atividades, como o motor os descreve. */
  property var dominios: []
  /** Último erro, { codigo, detalhe }, ou null. */
  property var erro: null
  /** Se a primeira leitura já terminou. */
  property bool pronto: false
  /** Notas do vault consultado por último, para completar links. */
  property var notas: []

  /** Total de atividades EM_ANDAMENTO em todos os vaults. */
  readonly property int emAndamento: dominios.reduce(function(soma, dominio) { return soma + dominio.emAndamento }, 0)

  /** Se a pasta ou o nome dos arquivos ainda não foram configurados. */
  readonly property bool pendente: pasta.trim() === "" || arquivo.trim() === ""
  readonly property string nomeDoArquivo: Modelo.nomeDeArquivo(arquivo)
  readonly property string raiz: pasta.trim().replace(/^~(?=\/|$)/, Quickshell.env("HOME") || "~")
  readonly property string motor: Modelo.caminhoLocal(Qt.resolvedUrl("bin/tarefas"))

  property var fila: []
  property var atual: null
  property string ultimaResposta: ""
  property var retida: null

  /** Avisa que um comando pedido por fora da interface falhou. */
  signal falhouPorFora(var erro)
  /** Emitido logo antes de `dominios` mudar. */
  signal vaiAplicar()

  /**
   * Coloca um comando na fila do motor.
   *
   * @param argumentos comando e seus argumentos
   * @param porFora se o pedido veio de outro programa
   */
  function envia(argumentos, porFora) {
    fila = fila.concat([{ argumentos: argumentos, porFora: porFora === true }])
    avanca()
  }

  /** Inicia o próximo comando da fila, se nenhum estiver rodando. */
  function avanca() {
    if (atual || fila.length === 0) return
    atual = fila[0]
    fila = fila.slice(1)
    processo.command = [motor, "--pasta", pasta, "--arquivo", arquivo].concat(atual.argumentos)
    processo.running = true
  }

  /** Relê todos os arquivos. */
  function atualiza() {
    if (!fila.some(function(pedido) { return pedido.argumentos[0] === "estado" })) envia(["estado"])
  }

  /**
   * Trata a resposta de um comando.
   *
   * @param texto JSON escrito pelo motor
   */
  function recebe(texto) {
    var pedido = atual
    var resposta = Modelo.leResposta(texto)
    atual = null
    if (resposta.ok) {
      if (pedido && pedido.argumentos[0] !== "estado") erro = null
      else if (erro && erro.leitura) erro = null
      if (resposta.dominios) aplica(texto, resposta.dominios)
    } else {
      var leitura = !!pedido && pedido.argumentos[0] === "estado"
      erro = { codigo: resposta.erro, detalhe: resposta.detalhe || "", leitura: leitura }
      if (leitura) aplica(texto, [])
      else atualiza()
      if (pedido && pedido.porFora) falhouPorFora(erro)
    }
    pronto = true
    Qt.callLater(avanca)
  }

  /**
   * Publica um novo estado, ou o guarda se a interface pediu para esperar.
   *
   * @param texto resposta original, usada para ignorar repetições
   * @param novos vaults descritos pelo motor
   */
  function aplica(texto, novos) {
    if (segura) {
      retida = { texto: texto, dominios: novos }
      return
    }
    if (texto === ultimaResposta) return
    ultimaResposta = texto
    vaiAplicar()
    dominios = novos
  }

  /**
   * Carrega os nomes das notas de um vault.
   *
   * @param dominio nome do vault
   */
  function buscaNotas(dominio) {
    if (buscador.running) return
    buscador.command = [motor, "--pasta", pasta, "--arquivo", arquivo, "notas", "--", dominio]
    buscador.running = true
  }

  /** Volta a observar a pasta depois de uma mudança de configuração. */
  function reinicia() {
    observador.running = false
    atualiza()
    religa.restart()
  }

  onSeguraChanged: {
    if (segura || !retida) return
    var guardada = retida
    retida = null
    aplica(guardada.texto, guardada.dominios)
  }
  onPastaChanged: Qt.callLater(reinicia)
  onArquivoChanged: Qt.callLater(reinicia)
  Component.onCompleted: Qt.callLater(reinicia)

  Process {
    id: processo
    stdout: StdioCollector {
      id: saida
      waitForEnd: true
    }
    onExited: dados.recebe(saida.text)
  }

  Process {
    id: buscador
    stdout: StdioCollector {
      id: nomes
      waitForEnd: true
    }
    onExited: {
      dados.notas = Modelo.leResposta(nomes.text).notas || []
    }
  }

  Process {
    id: observador
    command: [
      "inotifywait", "-m", "-r", "-q",
      "-e", "close_write,moved_to,moved_from,create,delete",
      "--format", "%w%f",
      "--exclude", "/(\\.git|\\.obsidian|\\.trash|node_modules)(/|$)",
      dados.raiz
    ]
    stdout: SplitParser {
      onRead: function(caminho) {
        if (Modelo.interessa(caminho, dados.nomeDoArquivo)) agrupa.restart()
      }
    }
    onExited: religaDepois.restart()
  }

  Timer {
    id: agrupa
    interval: 150
    onTriggered: dados.atualiza()
  }

  Timer {
    id: religa
    interval: 100
    onTriggered: if (!dados.pendente) observador.running = true
  }

  Timer {
    id: religaDepois
    interval: 30000
    onTriggered: {
      if (dados.pendente || observador.running) return
      observador.running = true
      dados.atualiza()
    }
  }
}
