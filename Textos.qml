import QtQuick
import qs.Commons as Commons
import "Modelo.js" as Modelo

/**
 * Textos da interface: no idioma do Omarchy ou no escolhido na configuração.
 */
QtObject {
  id: textos

  /** Código de um catálogo em `i18n/`, ou vazio para seguir o Omarchy. */
  property string idioma: ""

  readonly property var escolhidos: Modelo.leObjeto(catalogo.text)

  /**
   * @param chave nome do texto
   * @param reserva valor usado quando a chave não existe
   * @return texto traduzido
   */
  function t(chave, reserva) {
    return escolhidos[chave] || sistema.t(chave, reserva)
  }

  readonly property Commons.Translations sistema: Commons.Translations { directory: Qt.resolvedUrl("i18n") }

  readonly property Commons.WatchedFile catalogo: Commons.WatchedFile {
    path: /^[A-Za-z-]+$/.test(textos.idioma) ? Modelo.caminhoLocal(Qt.resolvedUrl("i18n/" + textos.idioma + ".json")) : ""
  }
}
