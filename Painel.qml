pragma ComponentBehavior: Bound
import QtQuick
import qs.Commons as Commons
import qs.Ui
import "Modelo.js" as Modelo

/**
 * Conteúdo do painel: abas por vault e por domínio dentro dele, atividades, campo de nova atividade e a
 * gaveta de concluídas, que sobe e ocupa a área das atividades.
 */
Item {
  id: painel

  required property var dados
  required property var textos
  /** Função que traduz um erro do motor. */
  required property var mensagem
  /** Se o painel está visível. */
  property bool aberto: false
  readonly property Item teclas: teclado

  property string escolhido: ""
  property string areaEscolhida: ""
  property bool gaveta: false
  property int cursor: -1
  property int origem: -1
  property int alvo: -1
  property var pontos: []

  readonly property var dominio: {
    var vaults = dados.dominios
    return vaults.find(function(vault) { return vault.nome === escolhido }) || vaults[0] || null
  }
  readonly property var areas: dominio ? dominio.areas : []
  /** Domínio selecionado dentro do vault, ou null quando todos aparecem. */
  readonly property var area: areas.find(function(area) { return area.nome === areaEscolhida }) || null
  readonly property string nomeDaArea: area ? area.nome : ""
  /** Onde as novas atividades entram, no formato aceito pelo motor. */
  readonly property string local: !dominio ? "" : (area ? dominio.nome + "/" + area.nome : dominio.nome)
  readonly property var grupos: Modelo.grupos(areas, textos.t("geral"))
  readonly property var tarefas: dominio ? Modelo.linhasDasTarefas(dominio.tarefas, grupos, nomeDaArea, false) : []
  readonly property var concluidas: dominio ? Modelo.linhasDosDias(dominio.dias, grupos, nomeDaArea) : []
  readonly property color cor: Commons.Color.popups.text
  readonly property string aviso: {
    if (dados.erro) return mensagem(dados.erro)
    if (!dominio) return dados.pronto ? textos.t("semVaults") : ""
    return dominio.avisos.length > 0 ? textos.t("aviso.ilegivel").replace("%1", function() { return painel.dominio.avisos.join(", ") }) : ""
  }

  /** Pede para fechar o painel. */
  signal fecha()

  implicitHeight: coluna.implicitHeight

  /**
   * Envia ao motor um comando sobre o vault da aba atual.
   *
   * @param comando nome do comando
   * @param argumentos demais argumentos
   */
  function pede(comando, argumentos) {
    if (dominio) dados.envia([comando, "--", dominio.nome].concat(argumentos))
  }

  /** Marca ou desmarca uma atividade. */
  function alterna(tarefa) {
    pede(tarefa.concluida ? "reabrir" : "concluir", [tarefa.arquivo, tarefa.chave])
  }

  /** Traz de volta uma atividade arquivada. */
  function restaura(item) {
    if (item.titulo === "") pede("restaurar", [item.arquivo, item.chave])
  }

  /** Abre uma nota no Obsidian, ou um endereço no programa padrão. */
  function abreLink(link) {
    if (link.tipo === "nota") pede("abrir", [link.alvo])
    else Qt.openUrlExternally(link.alvo)
    fecha()
  }

  /** Registra a atividade escrita no campo. */
  function adiciona() {
    var texto = campo.text.trim()
    if (texto === "" || !dominio) return
    irAoFim.local = local
    irAoFim.arquivo = (area ? area.nome + "/" : "") + dados.nomeDoArquivo
    irAoFim.quantidade = tarefas.length
    dados.envia(["adicionar", "--", local, texto])
    campo.clear()
  }

  /** Passa para a aba de um vault, com todos os domínios dele. */
  function escolhe(nome) {
    escolhido = nome
    escolheArea("")
  }

  /**
   * Mostra só um domínio do vault.
   *
   * @param nome domínio, ou vazio para todos
   */
  function escolheArea(nome) {
    areaEscolhida = nome
    cursor = -1
    lista.contentY = 0
    historico.contentY = 0
  }

  /**
   * Passa ao domínio vizinho, contando "todos" como o primeiro. Sem domínios, passa
   * ao vault vizinho.
   *
   * @param passo 1 para o próximo, -1 para o anterior
   */
  function avancaArea(passo) {
    if (areas.length === 0) return avancaAba(passo)
    var nomes = [""].concat(areas.map(function(area) { return area.nome }))
    escolheArea(nomes[(nomes.indexOf(nomeDaArea) + passo + nomes.length) % nomes.length])
  }

  /**
   * Passa à aba vizinha.
   *
   * @param passo 1 para a próxima, -1 para a anterior
   */
  function avancaAba(passo) {
    var vaults = dados.dominios
    if (vaults.length === 0) return
    escolhe(vaults[(vaults.indexOf(dominio) + passo + vaults.length) % vaults.length].nome)
  }

  /**
   * Move a seleção do teclado na lista visível.
   *
   * @param passo quantas linhas andar
   */
  function andaCursor(passo) {
    var linhas = gaveta ? concluidas : tarefas
    var proxima = cursor
    do proxima += passo
    while (proxima >= 0 && proxima < linhas.length && linhas[proxima].titulo !== "")
    if (proxima < 0 || proxima >= linhas.length) return
    cursor = proxima
    ;(gaveta ? historico : lista).positionViewAtIndex(cursor, ListView.Contain)
  }

  /** Executa a ação da linha selecionada pelo teclado. */
  function acionaCursor() {
    var linhas = gaveta ? concluidas : tarefas
    if (cursor < 0 || cursor >= linhas.length) return
    if (gaveta) restaura(linhas[cursor])
    else alterna(linhas[cursor])
  }

  /**
   * Sobe ou desce a atividade selecionada pelo teclado.
   *
   * @param passo 1 para baixo, -1 para cima
   */
  function reordenaCursor(passo) {
    if (gaveta || cursor < 0 || cursor >= tarefas.length || tarefas[cursor].titulo !== "" || tarefas[cursor].nivel > 0) return
    var destinos = Modelo.pontosDeSoltura(tarefas, cursor)
    var posicao = destinos.findIndex(function(ponto) { return ponto.linha === cursor })
    var destino = destinos[passo > 0 ? posicao + 2 : posicao - 1]
    if (!destino) return
    pede("mover", [tarefas[cursor].arquivo, tarefas[cursor].chave, destino.antes])
    cursor = passo > 0 ? destino.linha - (destinos[posicao + 1].linha - cursor) : destino.linha
  }

  /** Começa a arrastar uma atividade, segurando novos estados até soltar. */
  function comecaArrasto(posicao) {
    dados.segura = true
    pontos = Modelo.pontosDeSoltura(tarefas, posicao)
    origem = posicao
    cursor = -1
  }

  /**
   * Escolhe o ponto de soltura mais próximo do mouse.
   *
   * @param y posição vertical no conteúdo da lista
   */
  function arrasta(y) {
    var distancias = pontos.map(function(ponto) { return Math.abs(topoDaLinha(ponto.linha) - y) })
    alvo = distancias.indexOf(Math.min.apply(null, distancias))
  }

  /**
   * @param posicao posição na lista, podendo ser a seguinte à última
   * @return coordenada vertical do topo daquela posição
   */
  function topoDaLinha(posicao) {
    var item = lista.itemAtIndex(posicao)
    if (item) return item.y
    var anterior = lista.itemAtIndex(posicao - 1)
    return anterior ? anterior.y + anterior.height : (posicao === 0 ? 0 : Infinity)
  }

  /** Conclui o arrasto, gravando a nova ordem se ela mudou. */
  function terminaArrasto() {
    var ponto = pontos[alvo]
    var tarefa = tarefas[origem]
    origem = -1
    alvo = -1
    pontos = []
    if (ponto && tarefa && ponto.antes !== tarefa.chave) pede("mover", [tarefa.arquivo, tarefa.chave, ponto.antes])
    dados.segura = false
  }

  onGavetaChanged: cursor = -1
  onAbertoChanged: {
    cursor = -1
    if (aberto) return
    gaveta = false
    dados.erro = dados.erro && dados.erro.leitura ? dados.erro : null
  }

  Connections {
    target: painel.dados

    /** Mantém as listas na mesma altura quando o estado é trocado. */
    function onVaiAplicar() {
      var antes = [lista.contentY, historico.contentY]
      Qt.callLater(function() {
        [lista, historico].forEach(function(vista, i) {
          vista.forceLayout()
          vista.contentY = Math.max(0, Math.min(antes[i], vista.contentHeight - vista.height))
        })
        irAoFim.tenta()
      })
    }
  }

  QtObject {
    id: irAoFim
    property string local: ""
    property string arquivo: ""
    property int quantidade: 0

    /** Mostra a atividade recém-adicionada quando ela chega à lista. */
    function tenta() {
      if (local === "" || painel.local !== local || painel.tarefas.length <= quantidade) return
      var arquivos = painel.tarefas.map(function(tarefa) { return tarefa.arquivo })
      local = ""
      lista.positionViewAtIndex(arquivos.lastIndexOf(arquivo), ListView.Contain)
    }
  }

  PanelKeyCatcher {
    id: teclado
    anchors.fill: parent
    blocked: campo.activeFocus
    reorderable: true
    onMoveRequested: function(dx, dy) { dy !== 0 ? painel.andaCursor(dy) : painel.avancaArea(dx) }
    onTabRequested: function(direcao) { painel.avancaAba(direcao) }
    onActivateRequested: painel.acionaCursor()
    onReorderRequested: function(dy) { painel.reordenaCursor(dy) }
    onCloseRequested: painel.gaveta ? painel.gaveta = false : painel.fecha()
    onTextKey: function(tecla) {
      if (tecla === "n") {
        painel.gaveta = false
        campo.forceActiveFocus()
      } else if (tecla === "c") {
        painel.gaveta = !painel.gaveta
      }
    }

    Column {
      id: coluna
      width: parent.width
      spacing: Commons.Style.spacing.lg

      Flow {
        width: parent.width
        spacing: Commons.Style.spacing.sm

        Repeater {
          model: painel.dados.dominios

          Button {
            required property var modelData
            text: Commons.I18n.formatNumber(modelData.emAndamento) + " " + modelData.nome
            selected: !!painel.dominio && painel.dominio.nome === modelData.nome
            foreground: painel.cor
            onClicked: painel.escolhe(modelData.nome)
          }
        }
      }

      Flow {
        width: parent.width
        visible: painel.areas.length > 0
        spacing: Commons.Style.spacing.sm

        Repeater {
          model: painel.areas

          Button {
            required property var modelData
            text: Commons.I18n.formatNumber(modelData.emAndamento) + " " + modelData.nome
            selected: painel.nomeDaArea === modelData.nome
            foreground: painel.cor
            fontSize: Commons.Style.font.bodySmall
            onClicked: painel.escolheArea(selected ? "" : modelData.nome)
          }
        }
      }

      Text {
        width: parent.width
        visible: text !== ""
        textFormat: Text.PlainText
        text: painel.aviso
        wrapMode: Text.Wrap
        color: Commons.Color.urgent
        font.family: Commons.Style.font.family
        font.pixelSize: Commons.Style.font.bodySmall
      }

      Item {
        id: corpo
        width: parent.width
        height: Commons.Style.space(380)
        visible: !!painel.dominio
        clip: true

        ListView {
          id: lista
          anchors.top: parent.top
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.bottom: entrada.top
          anchors.bottomMargin: Commons.Style.spacing.lg
          enabled: !painel.gaveta
          interactive: false
          clip: true
          cacheBuffer: 100000
          model: painel.tarefas

          delegate: Item {
            id: item
            required property var modelData
            required property int index
            readonly property bool arrastada: painel.origem === index
            readonly property bool ehTitulo: modelData.titulo !== ""

            width: ListView.view.width
            height: ehTitulo ? nomeDoGrupo.implicitHeight : atividade.implicitHeight
            z: arrastada ? 1 : 0
            transform: Translate { y: item.arrastada ? arraste.deslocamento : 0 }

            Titulo {
              id: nomeDoGrupo
              visible: item.ehTitulo
              width: parent.width
              texto: item.modelData.titulo
            }

            Linha {
              id: atividade
              visible: !item.ehTitulo
              width: parent.width
              height: parent.height
              texto: item.modelData.texto
              concluida: item.modelData.concluida
              nivel: item.modelData.nivel
              destacada: item.arrastada || painel.cursor === item.index
              solta: item.arrastada
              onAcionada: painel.alterna(item.modelData)
              onLinkAberto: function(link) { painel.abreLink(link) }
            }

            DragHandler {
              id: arraste
              property real rolagemInicial: 0
              readonly property real deslocamento: activeTranslation.y + lista.contentY - rolagemInicial
              target: null
              enabled: !item.ehTitulo && item.modelData.nivel === 0
              xAxis.enabled: false
              cursorShape: active ? Qt.ClosedHandCursor : undefined
              onActiveChanged: {
                if (active) {
                  rolagemInicial = lista.contentY
                  painel.comecaArrasto(item.index)
                } else if (painel.origem === item.index) {
                  painel.terminaArrasto()
                }
              }
              onDeslocamentoChanged: if (active) painel.arrasta(item.y + deslocamento + (deslocamento > 0 ? item.height : 0))
            }

            Timer {
              interval: 16
              repeat: true
              running: arraste.active
              onTriggered: {
                var y = item.y + arraste.deslocamento - lista.contentY
                var passo = y < 0 ? -6 : (y + item.height > lista.height ? 6 : 0)
                lista.contentY = Math.max(0, Math.min(Math.max(0, lista.contentHeight - lista.height), lista.contentY + passo))
              }
            }
          }

          Rectangle {
            parent: lista.contentItem
            visible: painel.alvo >= 0
            width: lista.width
            height: Commons.Style.space(2)
            y: visible ? Math.min(painel.topoDaLinha(painel.pontos[painel.alvo].linha), lista.contentHeight - height) : 0
            z: 2
            color: Commons.Color.accent
          }

          WheelScroll { flickable: lista }
        }

        Row {
          id: entrada
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.bottom: parent.bottom
          anchors.bottomMargin: topo.height + Commons.Style.spacing.md
          enabled: !painel.gaveta
          spacing: Commons.Style.spacing.sm

          TextField {
            id: campo
            width: parent.width - mais.width - parent.spacing
            foreground: painel.cor
            maximumLength: 2000
            placeholderText: painel.dominio ? painel.textos.t("nova").replace("%1", function() { return painel.nomeDaArea || painel.dominio.nome }) : ""

            readonly property var trecho: activeFocus ? Modelo.linkAberto(text, cursorPosition) : null
            readonly property bool completando: trecho !== null
            readonly property var sugestoes: completando ? Modelo.sugere(painel.dados.notas, trecho, 6) : []
            property int sugestao: 0

            /** Troca o link aberto pela nota sugerida. */
            function completa(nota) {
              var feito = Modelo.completa(text, cursorPosition, nota)
              text = feito.texto
              cursorPosition = feito.posicao
              forceActiveFocus()
            }

            onCompletandoChanged: if (completando) painel.dados.buscaNotas(painel.dominio.nome)
            onSugestoesChanged: sugestao = 0
            Keys.onPressed: function(evento) {
              var aberta = sugestoes.length > 0
              var confirma = evento.key === Qt.Key_Return || evento.key === Qt.Key_Enter
              evento.accepted = true
              if (evento.key === Qt.Key_Escape) teclado.forceActiveFocus()
              else if (aberta && (confirma || evento.key === Qt.Key_Tab)) completa(sugestoes[sugestao])
              else if (aberta && evento.key === Qt.Key_Down) sugestao = (sugestao + 1) % sugestoes.length
              else if (aberta && evento.key === Qt.Key_Up) sugestao = (sugestao + sugestoes.length - 1) % sugestoes.length
              else if (confirma) painel.adiciona()
              else evento.accepted = false
            }
          }

          PanelActionButton {
            id: mais
            anchors.verticalCenter: parent.verticalCenter
            iconText: "󰐕"
            tooltipText: painel.textos.t("adicionar")
            foreground: painel.cor
            size: campo.height
            onClicked: painel.adiciona()
          }
        }

        BorderSurface {
          visible: campo.sugestoes.length > 0 && !painel.gaveta
          anchors.left: entrada.left
          anchors.bottom: entrada.top
          anchors.bottomMargin: Commons.Style.spacing.xs
          width: campo.width
          height: opcoes.height + Commons.Style.spacing.sm * 2
          radius: Commons.Style.cornerRadius
          color: Commons.Color.popups.background
          borderSpec: Commons.Border.controlSpec("normal", painel.cor, Commons.Color.accent)

          Column {
            id: opcoes
            x: Commons.Style.spacing.sm
            y: Commons.Style.spacing.sm
            width: parent.width - x * 2

            Repeater {
              model: campo.sugestoes

              Rectangle {
                id: opcao
                required property string modelData
                required property int index
                width: opcoes.width
                height: Commons.Style.spacing.popupRowHeight
                radius: Commons.Style.cornerRadius
                color: campo.sugestao === index || sobreOpcao.hovered ? Commons.Style.hoverFillFor(painel.cor, Commons.Color.accent) : "transparent"

                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  x: Commons.Style.spacing.md
                  width: parent.width - x * 2
                  textFormat: Text.PlainText
                  text: opcao.modelData
                  elide: Text.ElideRight
                  color: painel.cor
                  font.family: Commons.Style.font.family
                  font.pixelSize: Commons.Style.font.body
                }

                HoverHandler {
                  id: sobreOpcao
                  cursorShape: Qt.PointingHandCursor
                }

                TapHandler { onTapped: campo.completa(opcao.modelData) }
              }
            }
          }
        }

        Rectangle {
          id: fundo
          width: parent.width
          height: parent.height
          y: painel.gaveta ? 0 : parent.height - topo.height
          color: Commons.Color.popups.background

          Behavior on y {
            NumberAnimation {
              duration: Commons.Style.duration(painel.gaveta ? 220 : 160)
              easing.type: Easing.Bezier
              easing.bezierCurve: Commons.Style.easeOut
            }
          }

          Item {
            id: topo
            width: parent.width
            height: contador.height

            Button {
              id: contador
              readonly property int quantidade: painel.area ? painel.area.concluidas : (painel.dominio ? painel.dominio.concluidas : 0)
              anchors.left: parent.left
              text: painel.textos.t(quantidade === 1 ? "concluidos.um" : "concluidos.varios").replace("%1", Commons.I18n.formatNumber(quantidade))
              iconText: painel.gaveta ? "󰅀" : "󰅃"
              foreground: painel.cor
              fontSize: Commons.Style.font.bodySmall
              onClicked: painel.gaveta = !painel.gaveta
            }

            PanelActionButton {
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              iconText: "󰃢"
              tooltipText: painel.textos.t("limpar")
              foreground: painel.cor
              enabled: painel.tarefas.some(function(tarefa) { return tarefa.concluida })
              onClicked: painel.dados.envia(["limpar", "--", painel.local])
            }
          }

          ListView {
            id: historico
            anchors.top: topo.bottom
            anchors.topMargin: Commons.Style.spacing.sm
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            visible: painel.gaveta || fundo.y < corpo.height - topo.height
            interactive: false
            clip: true
            cacheBuffer: 100000
            model: painel.concluidas

            delegate: Item {
              id: registro
              required property var modelData
              required property int index
              readonly property bool ehTitulo: modelData.titulo !== ""
              width: ListView.view.width
              height: ehTitulo ? cabecalho.implicitHeight : guardada.implicitHeight

              Titulo {
                id: cabecalho
                visible: registro.ehTitulo
                width: parent.width
                texto: registro.modelData.titulo
                interno: registro.modelData.interno
              }

              Linha {
                id: guardada
                visible: !registro.ehTitulo
                width: parent.width
                height: parent.height
                texto: registro.modelData.texto
                nivel: registro.modelData.nivel
                concluida: true
                inteira: true
                destacada: painel.cursor === registro.index
                onAcionada: painel.restaura(registro.modelData)
                onLinkAberto: function(link) { painel.abreLink(link) }
              }
            }

            WheelScroll { flickable: historico }
          }

          Text {
            anchors.centerIn: historico
            visible: painel.gaveta && painel.concluidas.length === 0
            textFormat: Text.PlainText
            text: painel.textos.t("vazio.concluidos")
            color: painel.cor
            opacity: 0.6
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.body
          }
        }
      }
    }
  }
}
