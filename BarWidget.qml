pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.Commons as Commons
import qs.Ui
import "Modelo.js" as Modelo

/**
 * Ícone na barra, dono dos dados e do painel de atividades.
 */
BarWidget {
  id: root
  moduleName: "io.github.pedrogomesleite.tarefas"

  /** Contrato da barra: diz se o painel está aberto. */
  property bool opened: false
  property bool popoutSwitchClosing: false
  readonly property real openPanelIndicatorWidth: Commons.Style.bar.iconSize

  implicitWidth: botao.implicitWidth
  implicitHeight: botao.implicitHeight

  function open() {
    armazem.atualiza()
    opened = true
  }

  function close() { opened = false }

  function togglePanel() { opened ? close() : open() }

  /** Fecha cedendo o lugar ao painel de outro ícone. */
  function closeForPopoutSwitch() {
    popoutSwitchClosing = true
    close()
    Qt.callLater(function() { root.popoutSwitchClosing = false })
  }

  /**
   * Traduz um erro do motor.
   *
   * @param erro objeto { codigo, detalhe }
   * @return mensagem para o usuário
   */
  function mensagem(erro) {
    return traducoes.t("erro." + erro.codigo, traducoes.t("erro.sistema")).replace("%1", function() { return erro.detalhe })
  }

  /**
   * Registra uma atividade pedida por outro programa.
   *
   * @param dominio vault, ou vault e domínio separados por barra
   * @param texto descrição
   * @return "ok", ou o motivo da recusa
   */
  function adicionaPorFora(dominio, texto) {
    var local = dominio.trim()
    var vaults = [local, local.slice(0, Math.max(0, local.lastIndexOf("/")))].map(Modelo.simplifica)
    var conhecido = armazem.dominios.some(function(vault) { return vaults.includes(Modelo.simplifica(vault.nome)) })
    if (armazem.pronto && !conhecido) return "erro: dominio desconhecido"
    if (texto.trim() === "") return "erro: texto vazio"
    armazem.envia(["adicionar", "--", local, texto], true)
    return "ok"
  }

  Textos {
    id: traducoes
    idioma: String(root.setting("idioma", ""))
  }

  Dados {
    id: armazem
    pasta: String(root.setting("pasta", ""))
    arquivo: String(root.setting("arquivo", ""))
    onFalhouPorFora: function(erro) {
      Quickshell.execDetached(["notify-send", "-a", "Tarefas", "--", "Tarefas", root.mensagem(erro)])
    }
  }

  Commons.ShellIpc {
    target: root.moduleName

    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
    function toggle(): void { root.togglePanel() }
    function adicionar(dominio: string, texto: string): string { return root.adicionaPorFora(dominio, texto) }
    function limpar(): void { armazem.envia(["limpar"], true) }
    function atualizar(): void { armazem.atualiza() }
  }

  WidgetButton {
    id: botao
    anchors.fill: parent
    bar: root.bar
    text: "󰝖"
    active: armazem.pendente
    tooltipText: armazem.pendente ? traducoes.t("pendente") : traducoes.t("dica").replace("%1", Commons.I18n.formatNumber(armazem.emAndamento))
    onPressed: root.togglePanel()
  }

  KeyboardPanel {
    id: painel
    anchorItem: botao
    bar: root.bar
    owner: root
    open: root.opened
    popoutSwitchClosing: root.popoutSwitchClosing
    focusTarget: loadedContent ? loadedContent.teclas : null
    contentWidth: painel.fittedContentWidth(Commons.Style.space(420))
    contentHeight: painel.fittedContentHeight(painel.loadedContentHeight)
    content: Component {
      Painel {
        dados: armazem
        textos: traducoes
        mensagem: root.mensagem
        aberto: root.opened
        onFecha: root.close()
      }
    }
  }
}
