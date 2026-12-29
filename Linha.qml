import QtQuick
import qs.Commons as Commons
import "Modelo.js" as Modelo

/**
 * Uma atividade: ação à esquerda e descrição com links à direita.
 */
Item {
  id: linha

  /** Descrição em Markdown do Obsidian. */
  property string texto: ""
  property bool concluida: false
  /** Se aparece riscada e escurecida. */
  property bool apagada: concluida
  property int nivel: 0
  property bool destacada: false
  /** Se está sendo arrastada, com fundo opaco sobre as outras. */
  property bool solta: false
  /** Se a linha inteira executa a ação, e não só o ícone. */
  property bool inteira: false

  readonly property var formatado: Modelo.formata(texto)
  readonly property color cor: Commons.Color.popups.text
  readonly property bool sobreLink: descricao.hoveredLink !== ""

  /** O ícone, ou a linha inteira quando `inteira`, foi clicado. */
  signal acionada()
  /** Um link foi clicado; `link` é { tipo, alvo }. */
  signal linkAberto(var link)

  implicitHeight: Math.max(acao.height, descricao.implicitHeight + Commons.Style.spacing.sm * 2)

  Rectangle {
    anchors.fill: parent
    visible: linha.solta
    color: Commons.Color.popups.background
  }

  Rectangle {
    anchors.fill: parent
    radius: Commons.Style.cornerRadius
    color: linha.destacada || sobre.hovered ? Commons.Style.hoverFillFor(linha.cor, Commons.Color.accent) : "transparent"
  }

  HoverHandler {
    id: sobre
    cursorShape: linha.sobreLink || linha.inteira ? Qt.PointingHandCursor : Qt.ArrowCursor
  }

  TapHandler {
    enabled: linha.inteira
    onTapped: if (!linha.sobreLink) linha.acionada()
  }

  Item {
    id: acao
    anchors.left: parent.left
    anchors.leftMargin: linha.nivel * Commons.Style.space(18)
    anchors.top: parent.top
    width: Commons.Style.spacing.popupRowHeight
    height: Commons.Style.spacing.popupRowHeight

    Text {
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: linha.concluida ? "󰗠" : "󰄰"
      color: linha.concluida ? Commons.Color.accent : linha.cor
      opacity: linha.concluida || sobreAcao.hovered ? 1 : 0.7
      font.family: Commons.Style.font.family
      font.pixelSize: Commons.Style.font.iconLarge
    }

    HoverHandler {
      id: sobreAcao
      cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
      enabled: !linha.inteira
      onTapped: linha.acionada()
    }
  }

  Text {
    id: descricao
    anchors.left: acao.right
    anchors.leftMargin: Commons.Style.spacing.sm
    anchors.right: parent.right
    anchors.rightMargin: Commons.Style.spacing.lg
    anchors.verticalCenter: parent.verticalCenter
    textFormat: Text.StyledText
    text: linha.formatado.html
    wrapMode: Text.Wrap
    color: linha.cor
    linkColor: linha.apagada ? linha.cor : Commons.Color.accent
    opacity: linha.apagada ? 0.5 : 1
    font.family: Commons.Style.font.family
    font.pixelSize: Commons.Style.font.body
    font.strikeout: linha.apagada
    onLinkActivated: function(posicao) { linha.linkAberto(linha.formatado.links[Number(posicao)]) }
  }
}
