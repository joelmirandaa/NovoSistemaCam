# NovoSistemaCam

Sistema próprio para câmeras de segurança Wi-Fi, como alternativa aberta ao app e à nuvem de
fábrica. A proposta é sobrepor um sistema nosso à câmera para ter controle total: ver com baixa
latência, gravar onde quisermos e, no nível avançado, rodar o sistema dentro da própria câmera.

A documentação de cada etapa fica em [`docs/`](docs/README.md), com índice e páginas no mesmo formato.

## Por que

As câmeras Wi-Fi baratas (como as da plataforma Yoosee/Anyka) ficam presas ao app e à nuvem do
fabricante. Isso traz latência alta, armazenamento limitado ao cartão (que enche em poucos dias) e,
em vários casos, mensalidade de nuvem. Este projeto usa o stream RTSP local da câmera para devolver
o controle ao dono, sem depender da nuvem e, no lado do PC, sem precisar mexer na câmera.

## Os 4 métodos

O sistema se divide em dois lados, conforme onde o código roda.

Lado do PC (usa o RTSP pela rede, sem root, sem risco):

| # | Método | O que faz | Status |
|---|--------|-----------|--------|
| 1 | Webcam sem latência | Expõe a câmera como webcam virtual (Zoom, Meet, OBS) | funcionando |
| 2 | Gravar no PC (NVR) | Gravação longa no HD, retenção automática, apagar/restaurar, salvar/não salvar | funcionando |

Lado da câmera (roda dentro da câmera via cartão SD, precisa root):

| # | Método | O que faz | Status |
|---|--------|-----------|--------|
| 3 | Sistema sobreposto | Nosso sistema rodando dentro da câmera, entregue pelo cartão SD | pesquisa |
| 4 | Gravar no cartão (standalone) | Grava 24h mesmo com o PC desligado | pesquisa |

A diferença principal está em onde o código executa. Os métodos 1 e 2 rodam no PC e puxam o vídeo
pela rede, não tocam o cartão e funcionam em qualquer câmera com RTSP. Os métodos 3 e 4 rodam dentro
da câmera, carregados do cartão SD no boot, e por isso dependem de root e são específicos do chip
(Anyka AK3918).

## Começando (painel clicável)

A forma mais simples de usar tudo é pelo painel: uma janela só, com a imagem ao vivo da câmera em
cima e os botões embaixo para ligar a webcam, gravar, detectar movimento e gerir as gravações, sem
terminal.

Pré-requisitos: `mpv`, `ffmpeg` e o GTK do Python.

```bash
sudo apt install -y mpv ffmpeg python3-gi gir1.2-gtk-3.0
```

Instale o atalho no menu de aplicativos e abra o `NovoSistemaCam` com dois cliques:

```bash
./src/pc/install-panel.sh
```

Detalhes em [docs/painel.md](docs/painel.md).

## Usando por linha de comando

Quem preferir o terminal pode chamar cada função direto. O visualizador encontra a câmera na rede
sozinho, pelo MAC.

```bash
./src/pc/camera-view.sh        # substream 360p, menor latência
./src/pc/camera-view.sh main   # stream principal 720p
```

Para usar a câmera como webcam em Zoom, Meet ou OBS, veja [docs/webcam.md](docs/webcam.md).
Para gravar no PC com retenção e gestão das gravações, veja [docs/gravador.md](docs/gravador.md).
Para registrar eventos de movimento com snapshot, veja [docs/movimento.md](docs/movimento.md).

Para um diagnóstico rápido (câmera online, IP, portas, espaço das gravações):

```bash
./src/pc/camera-status.sh
```

Para o gravador subir sozinho no boot (serviço systemd), veja [docs/servico.md](docs/servico.md).

## Controle da câmera (motor, LED, infravermelho)

Mover a câmera (pan/tilt), ligar o LED e forçar o infravermelho na mão ainda não dá pelo PC: a câmera
só entrega o vídeo pela rede, e esse controle passa por um protocolo fechado do app. Depende de root
(método 3) ou de engenharia reversa desse protocolo, e fica para uma fase futura. O infravermelho,
porém, já liga sozinho no escuro: a câmera tem modo noturno automático, então a imagem continua
visível no escuro sem nenhum botão. Detalhes e o plano em [docs/hardware.md](docs/hardware.md).

## Estrutura do repositório

```
NovoSistemaCam/
├── README.md            este arquivo
├── docs/                documentação técnica e do processo
│   ├── README.md        índice da documentação
│   ├── painel.md        o painel clicável
│   ├── webcam.md        usar a câmera como webcam virtual
│   ├── gravador.md      gravar no PC: retenção e gestão
│   ├── movimento.md     detecção de movimento (snapshot e clipe)
│   ├── servico.md       rodar as funções como serviço do systemd
│   ├── cartao-sd.md     métodos 3 e 4: root pelo cartão SD
│   ├── hardware.md      a câmera por dentro (SoC Anyka, placa, PTZ)
│   ├── acesso-rtsp.md   como acessar o stream (portas, URLs, specs)
│   ├── latencia.md      análise e solução de latência
│   └── roadmap.md       os 4 métodos e as fases do projeto
└── src/
    └── pc/              código que roda no PC (métodos 1 e 2)
        ├── camera-gui.py          painel clicável (janela única, GTK)
        ├── camera-panel.sh        painel simples por diálogos (alternativa, zenity)
        ├── camera-view.sh         visualizador de baixa latência
        ├── camera-webcam.sh       webcam virtual (v4l2loopback)
        ├── camera-record.sh       gravação em blocos no PC
        ├── camera-motion.sh       detecção de movimento (snapshot e clipe)
        ├── camera-retention.sh    retenção automática por espaço
        ├── camera-manage.sh       gerir gravações (salvar, apagar, restaurar)
        ├── camera-status.sh       diagnóstico da câmera e das gravações
        ├── install-panel.sh       instala o atalho do painel no menu
        ├── install-service.sh     instala as funções como serviço
        ├── systemd/               units do systemd (gravador, retenção, movimento)
        ├── lib/common.sh          funções compartilhadas (descoberta de IP)
        └── NovoSistemaCam.desktop atalho do painel
```

## Status atual

- Acesso RTSP local mapeado e documentado
- Visualizador de baixa latência e webcam virtual funcionando (método 1)
- Gravador no PC com retenção, gestão e detecção de movimento com clipe (método 2)
- Painel clicável juntando todas as funções do PC, e tudo pode rodar como serviço
- Infravermelho automático no escuro; controle manual de motor e LED só com root (fase futura)
- Root via cartão SD (métodos 3 e 4), fase de pesquisa

## Aviso

Projeto para uso em equipamento próprio. Mexer em câmeras de terceiros sem autorização é ilegal.
O acesso à câmera (root/firmware) tem risco de inutilizar o aparelho. Os métodos do lado do PC não
têm esse risco.
