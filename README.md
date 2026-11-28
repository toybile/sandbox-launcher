# Sandbox Launcher

Abre o **Windows Sandbox** já do jeito que você quer: memória, internet, pasta compartilhada, wallpaper, apps instalados e configurados, tudo escolhido numa janela no estilo do Windows 11.

O Windows Sandbox é um Windows descartável que roda dentro do seu PC. Tudo o que acontece lá dentro some quando você fecha a janela. É ótimo para testar programas e arquivos suspeitos ou navegar sem deixar rastro.

## O que ele faz

- **Predefinições** prontas (Completo, Navegar, Isolado), e você salva as suas.
- **Medidor de isolamento** (clique para ver o que cada opção abre), que mostra o quanto o Sandbox fica separado do seu PC com as opções escolhidas.
- **Memória RAM, internet, placa de vídeo e copiar e colar**, ligados ou desligados.
- **Pasta compartilhada** com o PC, gravável ou só de leitura.
- **Wallpaper**: o mesmo do seu PC, o padrão ou uma imagem sua.
- **Apps instalados automaticamente**, na versão mais recente: Firefox, Chrome e WinRAR, e qualquer outro do winget pela busca (Brave, VLC, Python...). Você escolhe quais ficam fixados na barra de tarefas.
- **Apps do seu PC**: adicione qualquer programa ou instalador, ou peça para o launcher procurar os mais relevantes instalados. Lá dentro, ele tenta baixar o app de novo pelo winget; se não der, usa a pasta do programa no seu PC (só leitura) ou roda o instalador.
- **Busca** na lista de apps.
- **Idiomas**: português, inglês, espanhol, francês, alemão e italiano (ou o do sistema).
- **Apps já configurados**: os navegadores abrem direto no Google ou no DuckDuckGo, sem telas de boas-vindas e sem pedir para virar o padrão.
- **Limpeza da Microsoft** (cada item é opcional): esconder o Edge, barra de tarefas limpa, sem dicas e anúncios, Defender desligado.
- **Progresso** da preparação aparece na própria janela.

## Requisitos

- Windows 11 **Pro, Enterprise ou Education**. A edição Home não tem o Windows Sandbox.
- Virtualização ligada na BIOS. Para conferir, abra o Gerenciador de Tarefas, vá em Desempenho e depois em CPU, e veja se "Virtualização" está como Habilitado.
- Internet, para baixar os apps dentro do Sandbox.

## Instalar

1. Baixe o projeto (botão **Code** e depois **Download ZIP**) e extraia.
2. Dê dois cliques em **`Instalar.cmd`**.
3. Se o Windows Sandbox ainda não estiver ativado, o instalador oferece ativar e pede permissão de administrador. Depois disso, reinicie o PC.

O programa fica em `%LOCALAPPDATA%\Programs\Sandbox Launcher`, com atalho no menu Iniciar. Nenhum terminal fica aberto enquanto você usa.

Para desinstalar, vá em **Configurações**, **Aplicativos** e depois **Aplicativos instalados**, e procure **Sandbox Launcher**.

### Aviso do Windows ao instalar

Os scripts não têm assinatura digital, então o Windows ou o antivírus podem avisar na primeira vez. Se o arquivo vier de um ZIP baixado, clique com o botão direito no ZIP, escolha **Propriedades** e marque **Desbloquear** antes de extrair.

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
