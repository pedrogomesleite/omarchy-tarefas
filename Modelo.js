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
 * @param nome nome de vault ou de área
 * @return nome sem acentos nem maiúsculas, para comparar e ordenar
 */
function simplifica(nome) {
  return String(nome).trim().toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "")
}

/**
 * Lista os grupos em que as atividades de um vault são separadas, em ordem de título.
 *
 * @param areas áreas do vault
 * @param geral título do que não está em nenhuma área
 * @return lista de { area, titulo }, vazia quando o vault não tem áreas
 */
function grupos(areas, geral) {
  if (areas.length === 0) return []
  var lista = areas.map(function(area) { return { area: area.nome, titulo: area.nome } })
  lista.push({ area: "", titulo: geral })
  return lista.sort(function(a, b) {
    var primeiro = simplifica(a.titulo)
    var segundo = simplifica(b.titulo)
    return primeiro < segundo ? -1 : (primeiro > segundo ? 1 : 0)
  })
}

/**
 * Transforma atividades em uma lista plana de títulos de área e atividades.
 *
 * @param itens atividades vindas do motor
 * @param grupos grupos do vault, vazio para não separar
 * @param area área escolhida, ou vazio para todas
 * @param interno se os títulos ficam dentro de outro grupo
 * @return linhas com `titulo` ou com os dados da atividade
 */
function linhasDasTarefas(itens, grupos, area, interno) {
  var linhas = []
  var separa = area === "" && grupos.length > 0
  var visiveis = separa ? grupos : [{ area: area, titulo: "" }]
  visiveis.forEach(function(grupo) {
    var doGrupo = itens.filter(function(item) { return grupos.length === 0 || item.area === grupo.area })
    if (doGrupo.length === 0) return
    if (separa) linhas.push(linhaDeTitulo(grupo.titulo, interno))
    doGrupo.forEach(function(item) {
      linhas.push({ titulo: "", interno: false, texto: item.texto, arquivo: item.arquivo, chave: item.chave, nivel: item.nivel, concluida: item.concluida !== false })
    })
  })
  return linhas
}

/**
 * @param titulo texto do título
 * @param interno se fica dentro de outro grupo
 * @return linha de título
 */
function linhaDeTitulo(titulo, interno) {
  return { titulo: titulo, interno: interno, texto: "", arquivo: "", chave: "", nivel: 0, concluida: false }
}

/**
 * Transforma os dias arquivados em uma lista plana, separada por dia e por área.
 *
 * @param dias dias vindos do motor, do mais novo ao mais antigo
 * @param grupos grupos do vault, vazio para não separar
 * @param area área escolhida, ou vazio para todas
 * @return linhas com `titulo` ou com os dados da atividade
 */
function linhasDosDias(dias, grupos, area) {
  return dias.reduce(function(linhas, dia) {
    var doDia = linhasDasTarefas(dia.itens, grupos, area, true)
    return doDia.length === 0 ? linhas : linhas.concat(linhaDeTitulo(dia.dia, false), doDia)
  }, [])
}

/**
 * Calcula os pontos onde uma atividade arrastada pode ser solta. Só valem posições
 * entre atividades de primeiro nível do mesmo arquivo.
 *
 * @param tarefas linhas visíveis, com atividades e títulos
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
