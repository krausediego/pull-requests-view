# PRBar

App em SwiftUI para a barra de menus do macOS 14 ou posterior. Usa a conta ativa do GitHub CLI em github.com. O ícone mostra quantas PRs abertas aguardam sua revisão.

## Executar

É preciso ter Swift 6 e uma versão do GitHub CLI com suporte a `gh api --paginate --slurp`. Se ainda não houver uma sessão local, use `gh auth login --hostname github.com --web`.

```sh
make run
```

O comando compila, assina localmente e abre `dist/PRBar.app`. Para gerar o app sem abrir, use `make app`. Para rodar os testes, use `make test`. Também é possível abrir o Package.swift no Xcode.

## Uso

- **Todas** reúne PRs abertas por você, pedidos de revisão e menções diretas. Uma PR aparece uma vez, mesmo quando corresponde a várias buscas.
- **Para revisar** usa o filtro `review-requested:@me` do GitHub. **Minhas** usa o autor.
- A lista é ordenada pela última atividade. O ponto laranja indica uma atualização desde a última visualização. Clique na linha para abrir a PR no navegador.
- Use ⌘F para buscar, Esc para limpar a busca, ⌘R para atualizar e ⌘, para abrir as preferências. O botão no rodapé também dá acesso às preferências e à opção de encerrar.
- O intervalo padrão é de 5 minutos. É possível escolher 1, 5, 15 ou 30 minutos.

### Validação manual

Abra uma PR em rascunho com a conta ativa no GitHub CLI. No PRBar, pressione ⌘R e busque pelo título com ⌘F. Confira se a PR aparece em **Minhas** e **Todas** e se o clique abre a página correta no GitHub.

## Dados e limites

O app faz consultas GraphQL de leitura pelo executável `gh`. A autenticação fica a cargo do CLI. O PRBar salva nas preferências locais apenas o intervalo e os identificadores com datas das PRs visualizadas por conta. A lista fica em memória e continua disponível se houver uma falha de rede.

O monitor acompanha PRs abertas. O indicador de CI mostra o resultado agregado do último commit e a contagem de comentários considera a conversa geral da PR. Se uma das três buscas ultrapassar 1.000 resultados, a atualização falha para evitar uma contagem parcial.

As fontes Inter e Geist Mono e os ícones Lucide acompanham o app com as licenças em `Sources/PRBar/Assets`.
