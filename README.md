# Tarefas

Lista de atividades na barra do [Omarchy](https://omarchy.org), feita para vaults do [Obsidian](https://obsidian.md). As atividades ficam em arquivos Markdown comuns (`- [ ]` e `- [x]`), então podem ser editadas na barra, no Obsidian ou em qualquer editor. [English](README.en.md)

![Painel com as atividades e com as concluídas](preview.png)

- Uma aba por vault, com a quantidade em andamento, e uma segunda linha de abas para os domínios (pastas) dentro dele.
- Links `[[nota]]`, `[[nota#título|apelido]]`, `[texto](endereço)` e endereços soltos são clicáveis. Notas abrem no Obsidian; se a nota não existe, ele a cria.
- Ao digitar `[[` no campo, aparecem as notas do vault.
- Arraste uma atividade para mudar a ordem.
- As concluídas vão para `.done/dd-mm-yyyy.md`, ao lado do arquivo de origem, e podem ser trazidas de volta.
- Segue o tema do sistema e funciona em barras horizontais e verticais.

## Instalar

```bash
omarchy plugin add https://github.com/pedrogomesleite/omarchy-tarefas.git --enable
```

Depois faça a configuração abaixo. Sem ela, o ícone fica na cor de alerta e o painel avisa o que falta.

## Configuração pendente

Estes valores dependem do seu computador, por isso vêm vazios. O modelo está em [`configuracao.exemplo.json`](configuracao.exemplo.json).

| Opção | Obrigatória | O que preencher |
|---|---|---|
| `pasta` | sim | Pasta de um vault, ou uma pasta com vários. Aceita `~` |
| `arquivo` | sim | Nome dos arquivos de atividades, procurados em todas as subpastas |
| `idioma` | não | `pt` ou `en`. Vazio, segue o idioma do Omarchy |

```bash
omarchy bar set io.github.pedrogomesleite.tarefas pasta "PASTA"
omarchy bar set io.github.pedrogomesleite.tarefas arquivo "ARQUIVO.md"
```

Os valores ficam no seu `~/.config/omarchy/shell.json`, não na pasta do plugin.

Para deixar o ícone à esquerda da hora (troque `omarchy.clock` se usa outro relógio):

```bash
omarchy bar move io.github.pedrogomesleite.tarefas --before omarchy.clock
```

Cada vault precisa ter sido aberto ao menos uma vez no Obsidian para que os links funcionem.

## Usar

| Ação | Mouse | Teclado |
|---|---|---|
| Abrir ou fechar | clique no ícone | `Esc` fecha |
| Concluir ou reabrir | clique no círculo | setas e `Enter` |
| Trocar de vault | clique na aba | `Tab` |
| Ver um só domínio, ou todos de novo | clique na aba | `←` `→` |
| Nova atividade | campo de texto | `n` |
| Reordenar | arraste | `Ctrl` + setas |
| Ver as concluídas | clique no contador | `c` |
| Trazer uma concluída de volta | clique nela | setas e `Enter` |
| Guardar as concluídas em `.done` | vassoura | |

Uma atividade concluída continua na lista até ser guardada, e só então entra no contador. O dia é o de quando foi guardada. Uma concluída com subtarefas em andamento espera por elas. Pastas com ponto não aparecem no Obsidian.

## Domínios dentro de um vault

Cada pasta de primeiro nível que tenha um arquivo de atividades vira um domínio do vault:

```text
Casa/
├── Tarefas.md            Geral
├── Jardim/Tarefas.md     Jardim
└── Reforma/Tarefas.md    Reforma
```

- Para criar um domínio, crie a pasta com um arquivo de atividades, que pode estar vazio.
- Com só o vault selecionado, aparecem todas as atividades, separadas por domínio em ordem alfabética. As da raiz do vault ficam em "Geral".
- Com um domínio selecionado, a lista, o contador, a vassoura e as novas atividades valem só para ele. Sem nenhum, as novas vão para "Geral".
- As concluídas ficam separadas por dia e, dentro do dia, por domínio. Cada domínio tem a própria pasta `.done`.
- Arquivos em subpastas mais fundas contam para o domínio da pasta de primeiro nível.
- Uma atividade só pode ser arrastada dentro do próprio arquivo.

## Registrar atividades de outros programas

```bash
omarchy-shell io.github.pedrogomesleite.tarefas adicionar "Vault" "Revisar [[Nota]]"
omarchy-shell io.github.pedrogomesleite.tarefas adicionar "Vault/Domínio" "Revisar [[Nota]]"
```

É a chamada entre processos (IPC) do shell do Omarchy, e serve para scripts, atalhos e outros plugins. Responde `ok` ou o motivo da recusa. Também existem `limpar`, `atualizar`, `open`, `close` e `toggle`.

Sem o shell rodando, `bin/tarefas adicionar "Vault" "Texto"` grava direto no arquivo. Veja `bin/tarefas --help`.

## Avisar que uma atividade foi resolvida

```bash
~/.config/omarchy/plugins/io.github.pedrogomesleite.tarefas/bin/tarefas avisar "Vault" "Descrição exata da atividade"
```

Mostra uma notificação com os botões **Ver**, que abre o painel, e **Marcar como concluída**. O comando termina na hora, sem esperar o clique, e a notificação fica na tela até ser clicada ou fechada. Fechá-la não muda nada. Se a atividade tiver mudado ou já estiver concluída, o botão não altera o arquivo e avisa. Serve para scripts e agentes de IA.

## Guardar as concluídas ao desligar

O shell não avisa os plugins sobre o desligamento, então isso cabe a um script de desligamento seu, com:

```bash
~/.config/omarchy/plugins/io.github.pedrogomesleite.tarefas/bin/tarefas limpar --resumo
```

## Segurança dos dados

Cada mudança relê o arquivo, altera só a linha necessária e troca o arquivo de uma vez. Se ele mudou no meio, a operação recomeça sobre o conteúdo novo. Ao guardar, a atividade é gravada no destino antes de sair da origem: uma falha no meio pode repeti-la, mas não apagá-la.

Se existir `.git/vaults-sync.lock` na pasta configurada, ela também é usada como trava (`flock`), para não escrever durante um `git pull` feito por um script.

O plugin não acessa a rede.

## Dependências

Já vêm no Omarchy: `python3` (só a biblioteca padrão), `inotifywait` (`inotify-tools`), `omarchy-notification-send`, `notify-send` e `xdg-open`. O Obsidian é necessário apenas para abrir notas.

## Remover

```bash
omarchy plugin remove io.github.pedrogomesleite.tarefas
```

Suas atividades e as pastas `.done` permanecem. O plugin também deixa um arquivo de trava vazio em `~/.local/state/omarchy-tarefas`.

## Desenvolver

```bash
python3 -B -m unittest discover -s tests
omarchy plugin validate .
```

Depois de mudar um arquivo QML, rode `omarchy restart shell`: a recarga automática pode manter a versão antiga.

Licença MIT.
