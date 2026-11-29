# Sandbox Launcher

Abre o **Windows Sandbox** já do jeito que você quer: memória, internet, pasta compartilhada, wallpaper, apps instalados e configurados, tudo escolhido numa janela no estilo do Windows 11.

O Windows Sandbox é um Windows descartável que roda dentro do seu PC. Tudo o que acontece lá dentro some quando você fecha a janela. É ótimo para testar programas e arquivos suspeitos ou navegar sem deixar rastro.

<p align="center">
  <img src="docs/janela.png" alt="Janela principal do Sandbox Launcher" width="420">
  <img src="docs/isolamento.png" alt="Caixa que mostra o quanto o Sandbox fica isolado do PC" width="420">
</p>

## Antes de baixar: o seu PC tem o Sandbox?

O Windows Sandbox só existe no **Windows 11 Pro, Enterprise ou Education**. Para ver qual é o seu, abra **Configurações › Sistema › Sobre** e olhe a linha **Edição**.

- Se aparecer **Home**, o Sandbox não existe no seu Windows e este programa não vai funcionar. Se você instalar mesmo assim, o instalador avisa e não instala nada.
- Se aparecer **Pro**, **Enterprise** ou **Education**, pode seguir.

Também é preciso que a **virtualização** esteja ligada. Na maioria dos PCs ela já vem ligada. Para conferir, abra o Gerenciador de Tarefas (Ctrl + Shift + Esc), vá em **Desempenho › CPU** e veja se "Virtualização" está como **Habilitado**. Se não estiver, o programa explica o que fazer.

## Instalar em 3 passos

1. Clique no botão verde **Code** desta página e depois em **Download ZIP**.
2. Clique com o botão direito no ZIP baixado, escolha **Extrair tudo** e abra a pasta extraída.
3. Dê dois cliques em **`Instalar.cmd`**.

O instalador abre verificando o seu PC: Windows 11, edição, virtualização e se o Windows Sandbox está ligado. Se o PC não tiver como rodar o Sandbox, ele avisa e não instala nada. Se o Sandbox só estiver desligado, ele oferece ligar: o Windows pede permissão de administrador e, no fim, é preciso reiniciar o PC. Depois disso, procure **Sandbox Launcher** no menu Iniciar.

<p align="center"><img src="docs/instalador.png" alt="Instalador verificando o PC" width="380"></p>

### "O Windows protegeu o computador"

Na primeira vez, o Windows pode mostrar uma tela azul com esse aviso. Ela aparece para qualquer programa novo que ainda não tem assinatura digital paga, não porque algo errado foi encontrado. Para continuar, clique em **Mais informações** e depois em **Executar assim mesmo**.

Se preferir evitar o aviso, antes de extrair clique com o botão direito no ZIP, escolha **Propriedades**, marque **Desbloquear** e clique em **OK**.

## É seguro?

- **O código é aberto.** Tudo o que o programa faz está nos arquivos desta página, em texto legível (PowerShell). Não há nada compilado ou escondido.
- **Não pede administrador para funcionar.** Só pede uma vez, se você escolher ligar o Windows Sandbox, e isso é feito pelo próprio Windows.
- **Instala só na sua pasta de usuário** (`%LOCALAPPDATA%\Programs\Sandbox Launcher`), sem mexer no sistema.
- **Não coleta nem envia dados seus.** Ele só acessa a internet para mostrar os ícones dos apps e, dentro do Sandbox, para baixar os apps que você escolheu, sempre dos sites oficiais ou pelo winget da Microsoft.
- **O que roda no Sandbox fica no Sandbox.** A caixa de isolamento mostra, em porcentagem e em palavras simples, o que cada opção abre entre o Sandbox e o seu PC. Para testar um arquivo suspeito, use o nível **Máximo**.
- **Sai por inteiro.** Para desinstalar, vá em **Configurações › Aplicativos › Aplicativos instalados** e procure **Sandbox Launcher**.

## O que ele faz

- **Predefinições** prontas (Completo, Navegar, Isolado), e você salva as suas.
- **Medidor de isolamento** (clique para ver o que cada opção abre), que mostra o quanto o Sandbox fica separado do seu PC com as opções escolhidas.
- **Memória RAM, internet, placa de vídeo e copiar e colar**, ligados ou desligados.
- **Pasta compartilhada** com o PC, gravável ou só de leitura.
- **Wallpaper**: o mesmo do seu PC, o padrão ou uma imagem sua.
- **Apps instalados automaticamente**, na versão mais recente: Firefox, Chrome e WinRAR, e qualquer outro do winget pela busca (Brave, VLC, Python...). Você escolhe quais ficam fixados na barra de tarefas.
- **Apps do seu PC**: adicione qualquer programa ou instalador, ou peça para o launcher procurar os mais relevantes instalados. Lá dentro, ele tenta baixar o app de novo pelo winget; se não der, usa a pasta do programa no seu PC (só leitura) ou roda o instalador.
- **Busca** na lista de apps.
- **Idiomas**: português, inglês, espanhol, francês, alemão e italiano (ou o do sistema). O instalador também fala no idioma do Windows.
- **Apps já configurados**: os navegadores abrem direto no Google ou no DuckDuckGo, sem telas de boas-vindas e sem pedir para virar o padrão.
- **Limpeza da Microsoft** (cada item é opcional): esconder o Edge, barra de tarefas limpa, sem dicas e anúncios, Defender desligado.
- **Progresso** da preparação aparece na própria janela.
- **Avisos claros** quando o Sandbox não pode abrir (Windows Home, Sandbox desligado ou virtualização desligada), com o que fazer.

<p align="center"><img src="docs/ativar.png" alt="Aviso quando o Windows Sandbox está desligado" width="380"></p>

## Onde ficam as coisas

| O quê | Onde |
|---|---|
| Programa | `%LOCALAPPDATA%\Programs\Sandbox Launcher` |
| Suas predefinições e última escolha | `%LOCALAPPDATA%\Sandbox Launcher` |
| Pasta compartilhada (padrão, dá para trocar na janela) | `Documentos\Sandbox Compartilhado` |
| Registro da última preparação | `%LOCALAPPDATA%\Sandbox Launcher\status\preparacao.log` |

## Como funciona

A janela (`src/SandboxLauncher.ps1`, PowerShell + WPF) gera um arquivo `.wsb` com as opções escolhidas e abre o Sandbox. Lá dentro, `src/preparar.ps1` roda ao entrar no Windows: aplica o wallpaper e os ajustes, baixa os apps dos sites oficiais e os configura. Ele também escreve o progresso numa pasta que a janela acompanha.

Para acompanhar o progresso até no modo Isolado, o Sandbox sempre recebe uma pasta pequena com permissão de escrita. Ela só guarda o arquivo de status e o registro.

## Licença

MIT. Veja [LICENSE](LICENSE).
