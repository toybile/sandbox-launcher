# Sandbox Launcher

Lançador do Windows Sandbox em PowerShell + WPF (Windows 11). Repositório privado: toybile/sandbox-launcher.

## Decisões
- Abrir sempre por `conhost.exe --headless` para nunca mostrar terminal (o usuário odeia terminal aberto).
- Interface em português, estilo Windows 11: Mica Alt (DWMSBT=4), pílulas com destaque deslizante, chaves animadas, barra de rolagem fina que some parada.
- Sem efeitos de sombra (DropShadowEffect) em elementos com texto: deixam o texto borrado. Brilho do botão é uma camada separada.
- PowerShell não diferencia maiúsculas: nunca usar variáveis que só diferem na caixa (ex.: `` tema vs ``).
- Parâmetros numéricos de funções chamadas com `-1` precisam de `[int]` (senão chegam como texto).
- Apps são baixados dentro do Sandbox a cada abertura (nada é baixado no PC). Python vem do pacote NuGet (o instalador .exe trava no Sandbox); VLC pelo MSI. Cada instalador tem limite de 4 min.
- Testes: variável `SANDBOX_UI_TEST` aponta para um script que roda no lugar de `ShowDialog` (permite testar sem mexer na tela do usuário).
