.pragma library

/**
 * Links reconhecidos na descrição: [[nota|apelido]], [texto](destino) e endereços soltos.
 */
var LINKS = /!?\[\[([^\[\]|]+)(?:\|([^\[\]]+))?\]\]|\[([^\[\]]+)\]\(([^()\s]+)\)|(https?:\/\/[^\s<>]+)/g

/**
 * Neutraliza marcação para que o texto de uma nota nunca vire HTML na interface.
 *
 * @param texto texto vindo de um arquivo
 * @return texto seguro para Text.StyledText
 */
function escapa(texto) {
  return String(texto).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;")
}

/**
 * Classifica o destino de um link em Markdown.
 *
 * @param destino endereço escrito na nota
 * @return objeto com tipo "endereco" ou "nota", ou null quando o esquema não é permitido
 */
function destinoDe(destino) {
  if (/^(https?|mailto|obsidian):/i.test(destino)) return { tipo: "endereco", alvo: destino }
  if (/^[a-z][a-z0-9+.-]*:/i.test(destino)) return null
  try {
    return { tipo: "nota", alvo: decodeURIComponent(destino) }
  } catch (erro) {
    return { tipo: "nota", alvo: destino }
  }
}

/**
 * Converte a descrição de uma atividade para exibição.
 *
 * @param texto descrição em Markdown do Obsidian
 * @return objeto com `html` e `links`; cada href é a posição do destino em `links`
 */
function formata(texto) {
  var fonte = String(texto)
  var html = ""
  var links = []
  var cursor = 0
  var achado
  LINKS.lastIndex = 0
  while ((achado = LINKS.exec(fonte)) !== null) {
    var rotulo = achado[2] || achado[1] || achado[3] || achado[5]
    var destino = achado[1] ? { tipo: "nota", alvo: achado[1].trim() } : destinoDe(achado[4] || achado[5])
    html += escapa(fonte.slice(cursor, achado.index))
    if (destino) {
      html += "<a href=\"" + links.length + "\">" + escapa(rotulo) + "</a>"
      links.push(destino)
    } else {
      html += escapa(rotulo)
    }
    cursor = achado.index + achado[0].length
  }
  return { html: html + escapa(fonte.slice(cursor)), links: links }
}

/**
 * Descobre se o cursor está dentro de um link de nota ainda aberto.
 *
 * @param texto conteúdo do campo
 * @param posicao posição do cursor
 * @return trecho digitado depois de "[[", ou null fora de um link
 */
function linkAberto(texto, posicao) {
  var achado = /\[\[([^\[\]|#]*)$/.exec(String(texto).slice(0, posicao))
  return achado ? achado[1] : null
}

/**
 * Filtra as notas pelo trecho digitado, com as que começam por ele primeiro.
 *
 * @param notas nomes de notas do vault
 * @param consulta trecho digitado
 * @param limite quantidade máxima
 * @return nomes sugeridos
 */
function sugere(notas, consulta, limite) {
  var procurado = String(consulta).toLowerCase()
  var comeco = []
  var meio = []
  for (var i = 0; i < notas.length; i++) {
    var posicao = notas[i].toLowerCase().indexOf(procurado)
    if (posicao === 0) comeco.push(notas[i])
    else if (posicao > 0) meio.push(notas[i])
  }
  return comeco.concat(meio).slice(0, limite)
}

/**
 * Completa o link aberto com a nota escolhida.
 *
 * @param texto conteúdo do campo
 * @param posicao posição do cursor
 * @param nota nome da nota
 * @return objeto com o novo `texto` e a nova `posicao` do cursor
 */
function completa(texto, posicao, nota) {
  var inicio = String(texto).slice(0, posicao).replace(/\[\[[^\[\]]*$/, "[[" + nota + "]]")
  return { texto: inicio + String(texto).slice(posicao).replace(/^\]\]/, ""), posicao: inicio.length }
}

/**
 * Transforma os dias arquivados em uma lista plana de títulos e atividades.
 *
 * @param dias dias vindos do motor, do mais novo ao mais antigo
 * @return linhas com `titulo` ou com os dados da atividade
 */
function linhasDosDias(dias) {
  var linhas = []
  for (var i = 0; i < dias.length; i++) {
    linhas.push({ titulo: dias[i].dia, texto: "", arquivo: "", chave: "", nivel: 0 })
    for (var j = 0; j < dias[i].itens.length; j++) {
      var item = dias[i].itens[j]
      linhas.push({ titulo: "", texto: item.texto, arquivo: item.arquivo, chave: item.chave, nivel: item.nivel })
    }
  }
  return linhas
}

/**
 * Calcula os pontos onde uma atividade arrastada pode ser solta. Só valem posições
 * entre atividades de primeiro nível do mesmo arquivo.
 *
 * @param tarefas atividades visíveis
 * @param origem posição da atividade arrastada
 * @return lista de { linha, antes }: posição visual e chave da atividade seguinte
 */
function pontosDeSoltura(tarefas, origem) {
  var arquivo = tarefas[origem].arquivo
  var pontos = []
  var ultima = -1
  for (var i = 0; i < tarefas.length; i++) {
    if (tarefas[i].arquivo !== arquivo) continue
    ultima = i
    if (tarefas[i].nivel === 0) pontos.push({ linha: i, antes: tarefas[i].chave })
  }
  pontos.push({ linha: ultima + 1, antes: "" })
  return pontos
}

/**
 * Diz se uma mudança no disco interessa ao plugin.
 *
 * @param caminho caminho avisado pelo inotify
 * @param arquivo nome configurado dos arquivos de atividades
 * @return true quando a lista precisa ser relida
 */
function interessa(caminho, arquivo) {
  var nome = String(caminho).split("/").pop()
  if (/^\.tarefas-.*\.tmp$/.test(nome)) return false
  return nome === arquivo || /\/\.done(\/|$)/.test(caminho) || nome.indexOf(".") === -1
}

/**
 * @param nome nome configurado, com ou sem extensão
 * @return nome com a extensão .md, ou vazio se ainda não foi configurado
 */
function nomeDeArquivo(nome) {
  var limpo = String(nome || "").trim()
  return limpo === "" || /\.md$/i.test(limpo) ? limpo : limpo + ".md"
}

/**
 * @param texto saída do motor
 * @return resposta interpretada, ou uma falha quando a saída não é JSON
 */
function leResposta(texto) {
  try {
    return JSON.parse(texto)
  } catch (erro) {
    return { ok: false, erro: "sistema", detalhe: "bin/tarefas" }
  }
}

/**
 * @param texto conteúdo de um arquivo JSON
 * @return objeto lido, ou um objeto vazio
 */
function leObjeto(texto) {
  try {
    return JSON.parse(texto) || {}
  } catch (erro) {
    return {}
  }
}

/**
 * @param url endereço file://
 * @return caminho no sistema de arquivos
 */
function caminhoLocal(url) {
  return decodeURIComponent(String(url).replace(/^file:\/\//, ""))
}
