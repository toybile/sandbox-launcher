# Sandbox Launcher

Lançador do Windows Sandbox em PowerShell + WPF (Windows 11). Repositório privado: toybile/sandbox-launcher.

## Decisões
- Abrir sempre por `conhost.exe --headless` para nunca mostrar terminal (o usuário odeia terminal aberto).
- Interface em português, estilo Windows 11: Mica Alt (DWMSBT=4), pílulas com destaque deslizante, chaves animadas, barra de rolagem fina que some parada.
- Sem efeitos de sombra (DropShadowEffect) em elementos com texto: deixam o texto borrado. Brilho do botão é uma camada separada.
- PowerShell não diferencia maiúsculas: nunca usar variáveis que só diferem na caixa (ex.: `` tema vs ``).
- Parâmetros numéricos de funções chamadas com `-1` precisam de `[int]` (senão chegam como texto).
- Apps são baixados dentro do Sandbox a cada abertura (nada é baixado no PC). Python vem do pacote NuGet (o instalador .exe trava no Sandbox); VLC pelo MSI. Cada instalador tem limite de 4 min.
- Cor de destaque segue a do Windows (UISettings: AccentDark1 no claro, AccentLight2 no escuro). Ícone próprio em `src/icone.ico`, gerado por `tools/gerar-icone.ps1`.
- Predefinições em duas linhas fixas: as 3 prontas em blocos iguais (ícone, nome e resumo); abaixo, "Suas" numa grade de 3 colunas que cresce para baixo (nada de rolagem lateral, que cortava a partir da 3ª), com as do usuário em blocos do mesmo tamanho, só com contorno, e um bloco "+ Salvar atual" sempre na última casa. As do usuário têm "…" no canto, visível só ao passar o mouse, e botão direito (Renomear, Trocar ícone, Excluir) e o ícone clicável; o ícone é escolhido ao salvar.
- Rodapé numa linha: nome da predefinição, resumo em ícones com dica, botão Abrir e uma seta com: Abrir sem preparar, Salvar .wsb (com pasta "(arquivos)" ao lado), Criar atalho da predefinição (`-Abrir "Nome"`), Ver registro.
- Apps do PC: linhas compactas com ícone real do programa, X só ao passar o mouse, filtro Todos/Ligados, ligados primeiro, agrupados por categoria automática (botão direito move de categoria).
- Nada de ContextMenu nem MessageBox nativos (ficam feios): menus são a folha que sobe do rodapé (`Show-Sheet`, itens com `a = { param($v) ... }` e `v`, porque o bloco roda depois e não enxerga variáveis da montagem) e perguntas/edições usam a caixa central estilo Windows 11 (`Show-Dlg`).
- Botão Abrir vira "Fechar Sandbox" vermelho quando o Sandbox está aberto (confirma na caixa). Excluir predefinição não pergunta: o aviso tem "Desfazer". F2 renomeia, Delete exclui, Esc fecha folha e caixa.
- A selecionada fica preenchida com o destaque. Sem linha de detalhes abaixo (o rodapé já mostra). A barra de progresso antiga do rodapé não é mais usada: o progresso fica só no modo compacto.
- Modo compacto: ao abrir o Sandbox (ou se ele já estiver aberto) a janela encolhe para a altura do conteúdo (cresce só enquanto a caixa de confirmação está aberta) e mostra só ícone e nome do modo, estado (Iniciando, Preparando N%, Pronto há X min), barra de progresso e Fechar. Volta ao tamanho anterior quando o Sandbox fecha. Avisos simples não aparecem nesse modo, e não há aviso de "Abrindo".
- Armadilhas já vistas: `R` é alias de Invoke-History (não usar como nome de função); `$t` local apaga o tema `$T`; `@(@(a,b))` achata; ConvertFrom-Json de um array no PS 5 vira um item só (atribuir a variável antes do foreach); `GetNewClosure` perde as funções do script.
- Apps do PC: seção recolhível que começa vazia. "Adicionar app" (exe = pasta do PC; msi ou nome com setup/install = instalador) e "Procurar apps relevantes" (`winget list` + registro de desinstalação, em runspace para não travar a janela; filtra runtimes, drivers e o que já está no catálogo). Dentro do Sandbox: tenta o winget (instalado na hora a partir do GitHub), senão atalho para a pasta mapeada só leitura em `C:\PcApps\N`, senão roda o instalador (msi silencioso; exe abre na tela).
- Modo portátil: `portatil.txt` ao lado do script guarda os dados na própria pasta (usado na cópia pessoal do usuário).
- Testes: variável `SANDBOX_UI_TEST` aponta para um script que roda no lugar de `ShowDialog` (permite testar sem mexer na tela do usuário).
