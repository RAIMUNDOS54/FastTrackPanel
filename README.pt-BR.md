# FastTrackPanel: M-Audio Fast Track Pro no Windows 11 e Windows 10

[English](README.md) | Português (Brasil) | Site: <https://raimundos54.github.io/FastTrackPanel/pt-br/>

Uma ferramenta gratuita e de código aberto para a interface de áudio USB **M-Audio Fast Track Pro** no
**Windows 11** e no **Windows 10**. Ela corrige o **som abafado depois que o Windows inicia**, controla os canais e os
dispositivos padrão da Fast Track Pro e pode passar a interface do **driver da M-Audio** para o **driver USB Audio do
próprio Windows** (e voltar).

**[Baixar o FastTrackPanel-Setup.exe](https://github.com/RAIMUNDOS54/FastTrackPanel/releases/latest/download/FastTrackPanel-Setup.exe)**
(120 KB, sem direitos de administrador) ou o
[zip portátil](https://github.com/RAIMUNDOS54/FastTrackPanel/releases/latest/download/FastTrackPanel-portable.zip).

![Janela do FastTrackPanel](docs/screenshot.png)

## Existe driver da M-Audio Fast Track Pro para Windows 11?

Oficial, não. O último pacote da M-Audio para a Fast Track Pro é o **6.1.11**, com o driver **5.10.0.5142**
(`MAudioFastTrackPro.sys`, de 2015), feito para o Windows 10. Ele instala e funciona no Windows 11, mas muitos donos
relatam problemas. O FastTrackPanel contorna o mais comum e dá uma saída para os outros.

## Problemas que ele ajuda a resolver

| Sintoma | O que o FastTrackPanel faz |
|---|---|
| **Som abafado, "debaixo d'água", sem brilho ou distorcido logo depois que o Windows inicia ou após o logon** | Corrige sozinho 30 s depois de cada logon, do jeito que você faria à mão: desmarca e marca de novo a saída no M-Audio Panel. |
| **O som só volta depois de desativar e ativar a Fast Track Pro no painel dela** | O botão **Reset output** e o reset automático fazem isso por você e conferem se deu certo. |
| **O som fica abafado depois, no meio de uma música, vídeo ou filme** | Aperte **Ctrl+Alt+F** em qualquer lugar: o mesmo reset, sem abrir nada (atalho "Reset Fast Track Pro output" no menu Iniciar). |
| **Tela azul (BSOD) citando `MAudioFastTrackPro.sys`** (`DRIVER_IRQL_NOT_LESS_OR_EQUAL`, `IRQL_NOT_LESS_OR_EQUAL`, `DRIVER_POWER_STATE_FAILURE`), muitas vezes com o PC sob carga pesada | **Driver...** passa a interface para o driver do próprio Windows, e o driver antigo deixa de ser carregado. |
| **Segurança do Windows > Integridade da memória não liga por causa de um driver incompatível da M-Audio** | O mesmo: com o driver do Windows o pacote da M-Audio é removido (uma cópia fica guardada para voltar). |
| **Saídas ou entradas sumidas, dispositivo padrão errado depois de reiniciar** | Liga e desliga canais e define a saída e a entrada padrão numa só janela. |

O FastTrackPanel não altera nem substitui o driver da M-Audio. Ele usa o driver como está instalado, ou o driver do
próprio Windows.

## Download e instalação

1. Instale o driver da Fast Track Pro pelo site da M-Audio, se ainda não estiver instalado.
2. Execute o [FastTrackPanel-Setup.exe](https://github.com/RAIMUNDOS54/FastTrackPanel/releases/latest/download/FastTrackPanel-Setup.exe).
   Ele instala só para o seu usuário (`%LOCALAPPDATA%\Programs\FastTrackPanel`). O Windows SmartScreen pode avisar
   sobre um editor desconhecido, porque o programa ainda não tem assinatura digital: clique em *Mais informações* e
   depois em *Executar assim mesmo*.
3. Deixe marcado "Corrigir o som abafado automaticamente após o logon".

Os checksums estão no `SHA256SUMS.txt` da [página da versão](https://github.com/RAIMUNDOS54/FastTrackPanel/releases/latest).
Para desinstalar: Configurações > Aplicativos. Um programa de 64 KB, sem driver e sem serviço; o runtime do Visual
Basic 6 de que ele precisa já vem no Windows.

## Uso

| Controle | O que faz |
|---|---|
| Channels (canais) | Todos os canais da Fast Track Pro que o Windows mostra. Desmarcar um desativa o canal (painel Som do Windows > Desativar). |
| Default output / Default input | Torna aquele canal o padrão do Windows (todas as funções). |
| Reset the output automatically after logon | Cria ou remove um atalho na sua pasta Inicializar que executa `FastTrackPanel.exe /reset /delay 30`. |
| Reset by restarting the Fast Track Pro | Faz o Reset e o Ctrl+Alt+F reiniciarem o aparelho por software, como desconectar e reconectar (veja abaixo). Pede permissão de administrador uma vez. |
| Reset output | Faz o reset agora. **Ctrl+Alt+F** faz o mesmo de qualquer lugar. |
| Driver... | Alterna entre o driver da M-Audio e o driver do Windows (veja abaixo). |
| M-Audio... / Sound... | Abre o M-Audio Panel / o painel Som do Windows. |

Com o driver da M-Audio, os canais desligados no M-Audio Panel não existem para o Windows, por isso não aparecem na
lista.

### Reiniciar o aparelho (quando o som some, não só fica abafado)

Às vezes, com o PC ligado há muito tempo, a saída S/PDIF fica muda ou continua abafada e ligar e desligar a saída não
resolve mais; só desconectar o cabo USB ou reiniciar o Windows traz o som de volta, e puxar o cabo pode travar o
Windows (tela azul) com esse driver antigo. Com "Reset by restarting the Fast Track Pro" marcado, o Reset e o
Ctrl+Alt+F reiniciam o aparelho por software: o Windows para e liga o aparelho em ordem (`pnputil /restart-device`, o
mesmo que Desativar e Ativar no Gerenciador de Dispositivos), e o driver carrega de novo com os canais e a taxa de
amostragem que ele mesmo guardou. Nada é alterado. O som para por alguns segundos. Marcar a opção pede permissão de
administrador uma vez: ela cria uma tarefa agendada "FastTrackPanel - restart the Fast Track Pro" com privilégios
elevados, que o Reset depois inicia sem pedir nada. O reset do logon continua com o liga-desliga da saída. Detalhes
em `%LOCALAPPDATA%\FastTrackPanel\restart.log`.

### Como o reset funciona

O M-Audio Panel desenha os próprios controles, então o FastTrackPanel abre o Panel (ou usa o que já estiver
aberto), clica na caixa da saída ativa (Outputs 1 & 2 ou Outputs 3 & 4), espera o Windows informar que essa saída
sumiu, clica de novo, espera ela voltar, define outra vez a saída e a entrada padrão e fecha o Panel se foi ele que
o abriu. Se o primeiro clique não tiver efeito, ele para sem mudar nada. O resultado vai para `FastTrackPanel.log`,
ao lado do executável. As posições dos cliques foram medidas no Panel 6.1.11.

O M-Audio Panel trava os controles dos canais enquanto o áudio está tocando ("The channel controls are disabled because audio is streaming") e ignora o clique. O FastTrackPanel então não muda nada e avisa: pause a reprodução e aperte Ctrl+Alt+F de novo. (A versão 1.0.4 forçava a liberação passando a reprodução para outro dispositivo e desativando a saída da Fast Track no Windows; com o driver da M-Audio isso podia deixar o som quebrado até reiniciar o Windows, por isso saiu na 1.0.5.)

### Driver da M-Audio ou driver do Windows?

| | Driver da M-Audio | Driver USB Audio do Windows |
|---|---|---|
| Som abafado depois de iniciar | sim (o FastTrackPanel corrige) | não |
| Travamentos causados por `MAudioFastTrackPro.sys` | possíveis | não |
| Bits / taxa de amostragem | 24 bits, até 96 kHz | 16 bits, saída em 44,1 kHz |
| ASIO, M-Audio Panel | sim | não (ASIO4ALL ou FlexASIO podem dar ASIO) |
| Saídas | 1/2 e 3/4 (S/PDIF) | 1/2 e 3/4 (o S/PDIF segue as 3/4) |
| Gravação de voz, no nosso teste | mais cheia | mais fina (cerca de 6 dB a mais entre 8 e 12 kHz) |

**Driver...** guarda o pacote de driver da M-Audio em `%LOCALAPPDATA%\FastTrackPanel\M-Audio driver` antes de
removê-lo, para você voltar quando quiser. O Windows pede permissão de administrador; o som para por cerca de um
minuto. Feche antes o Audition, a sua DAW e outros programas de áudio. Se o Windows não conseguir descarregar o
driver antigo na hora, ele pede para reiniciar; depois abra o FastTrackPanel uma vez (ou deixe o reset do logon
rodar) e ele ativa os canais novos e restaura a saída e a entrada padrão. Os detalhes vão para
`%LOCALAPPDATA%\FastTrackPanel\driver-switch.log`.

### Linha de comando

O resultado é gravado em `FastTrackPanel.out`, ao lado do executável.

```
FastTrackPanel.exe /list                     canais, estados, padrões, ids dos endpoints
FastTrackPanel.exe /reset [/delay <s>]       o reset (reinício do aparelho quando configurado; com /delay sempre o liga-desliga da saída)
FastTrackPanel.exe /restart-device          o reinício do aparelho (precisa da tarefa, veja acima)
FastTrackPanel.exe /install | /uninstall     reset automático após o logon, ligado / desligado
FastTrackPanel.exe /driver windows | maudio  troca de driver (pede permissão de administrador)
FastTrackPanel.exe /enable <id> | /disable <id> | /default <id>
```

### Nomes dos canais

O driver da M-Audio chama os canais de "Line 1/2" e "S/PDIF"; o driver do Windows chama todos de "Analog
Connector". O FastTrackPanel mostra os nomes do M-Audio Panel nos dois casos. Para renomear um canal, copie
`FastTrackPanel.ini.example` para `FastTrackPanel.ini` (os ids vêm do `/list`).

## Doações

O FastTrackPanel é gratuito. Se ele salvou a sua Fast Track Pro, você pode apoiar o projeto por **Pix**:

<img src="docs/pix.png" width="220" height="220" alt="QR Code Pix para doação ao FastTrackPanel">

- **Chave Pix (aleatoria):** 6005a6d7-fdba-482b-b7e3-b8f4acfa1e2c
- **Pix copia e cola:**

  ```
  00020126830014br.gov.bcb.pix01366005a6d7-fdba-482b-b7e3-b8f4acfa1e2c0221Doacao FastTrackPanel5204000053039865802BR5914GABRIEL VELOSO6006BRASIL62070503***6304DB36
  ```

Fora do Brasil: [PayPal](https://www.paypal.com/donate/?business=punkore8%40gmail.com&no_recurring=0&item_name=FastTrackPanel&currency_code=USD) (punkore8@gmail.com).

## Compilação

Visual Basic 6 (SP6) e NSIS 3: `powershell -NoProfile -File build.ps1 -Release` gera `FastTrackPanel.exe`,
`dist\FastTrackPanel-Setup.exe`, `dist\FastTrackPanel-portable.zip` e `dist\SHA256SUMS.txt`. Os fontes precisam
manter as quebras de linha do Windows (CRLF) (`.gitattributes`); o VB6 não carrega um formulário só com LF.

## Observações

- Não é afiliado nem endossado pela inMusic Brands (M-Audio) ou pela Avid. M-Audio e Fast Track são marcas delas,
  usadas aqui só para dizer para qual hardware esta ferramenta serve.
- O FastTrackPanel não inclui nem altera nenhum arquivo da M-Audio. O reset precisa do pacote de driver e do Panel
  da própria M-Audio, instalados a partir do site da M-Audio.
- Ativar, desativar e escolher o dispositivo padrão usa a `IPolicyConfig`, a interface não documentada que o
  próprio painel Som do Windows usa; uma versão futura do Windows pode mudá-la.
- Licença: [MIT](LICENSE).

Palavras-chave: driver M-Audio Fast Track Pro Windows 11, Fast Track Pro Windows 10, Fast Track Pro não funciona,
som abafado, som distorcido, sem som depois de reiniciar, tela azul MAudioFastTrackPro.sys, BSOD, integridade da
memória driver incompatível, painel M-Audio desativar e ativar, saída S/PDIF, interface de áudio USB.
