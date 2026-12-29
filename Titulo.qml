import QtQuick
import qs.Commons as Commons

/**
 * Título de um grupo de atividades: um dia ou um domínio.
 */
Item {
  id: titulo

  property string texto: ""
  /** Se é um grupo dentro de outro, mostrado menor e mais claro. */
  property bool interno: false

  implicitHeight: rotulo.implicitHeight + (interno ? Commons.Style.spacing.sm : Commons.Style.spacing.lg) * 2

  Text {
    id: rotulo
    anchors.verticalCenter: parent.verticalCenter
    x: Commons.Style.spacing.md
    width: parent.width - x * 2
    textFormat: Text.PlainText
    text: titulo.texto
    elide: Text.ElideRight
    color: Commons.Color.popups.text
    opacity: titulo.interno ? 0.7 : 1
    font.family: Commons.Style.font.family
    font.pixelSize: titulo.interno ? Commons.Style.font.bodySmall : Commons.Style.font.subtitle
    font.bold: true
  }
}
