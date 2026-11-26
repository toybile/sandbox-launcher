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
- Predefinições em cartões (ícone, nome, resumo) com um cartão "Salvar atual" no fim.
- Apps do PC: seção recolhível que começa vazia. "Adicionar app" (exe = pasta do PC; msi ou nome com setup/install = instalador) e "Procurar apps relevantes" (`winget list` + registro de desinstalação, em runspace para não travar a janela; filtra runtimes, drivers e o que já está no catálogo). Dentro do Sandbox: tenta o winget (instalado na hora a partir do GitHub), senão atalho para a pasta mapeada só leitura em `C:\PcApps\N`, senão roda o instalador (msi silencioso; exe abre na tela).
- Modo portátil: `portatil.txt` ao lado do script guarda os dados na própria pasta (usado na cópia pessoal do usuário).
- Testes: variável `SANDBOX_UI_TEST` aponta para um script que roda no lugar de `ShowDialog` (permite testar sem mexer na tela do usuário).
