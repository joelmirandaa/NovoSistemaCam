# Detecção de movimento

Item opcional do método 2. Em vez de olhar o vídeo o tempo todo, o detector observa o stream e
registra um evento quando algo se mexe na cena, salvando um snapshot e, se pedido, um clipe de vídeo
do momento. É leve: não recodifica nada. Para gravação contínua em paralelo, rode o
[`camera-record.sh`](gravador.md) junto.

## Como usar

Pré-requisito: `ffmpeg`.

```bash
./src/pc/camera-motion.sh        # usa o substream (mais leve)
./src/pc/camera-motion.sh main   # usa o stream principal
```

Os eventos vão para `recordings/eventos/`:

- `motion.log`: uma linha por evento, com data, hora e pontuação.
- `AAAA-MM-DD_HH-MM-SS.jpg`: um snapshot por evento (640x360, colorido), nomeado pelo horário.
- `AAAA-MM-DD_HH-MM-SS.mp4`: no modo clipe, o trecho de vídeo do evento (mesmo nome do snapshot).

Deixe rodando em um terminal. `Ctrl+C` para parar.

## Clipe de vídeo do evento

Por padrão o detector só salva o snapshot. Para salvar também um clipe de vídeo de cada evento,
ligue o modo clipe:

```bash
MOTION_CLIP=1 ./src/pc/camera-motion.sh
```

O clipe inclui alguns segundos **antes** do movimento (pré-roll), não só depois. Isso importa: se a
gravação só começasse ao detectar, o atraso de conexão faria perder justamente o instante em que
algo entrou na cena. Para conseguir o pré-roll sem uma segunda conexão, a mesma conexão que detecta
também grava o stream em segmentos curtos num buffer circular (`recordings/eventos/.buffer/`). No
evento, os segmentos que cobrem a janela são juntados num mp4 sem recodificar, e o snapshot é tirado
do próprio clipe.

Ajuste a janela com `MOTION_PREROLL` e `MOTION_POSTROLL` (em segundos). Logo após ligar o detector o
pré-roll vem mais curto, porque o buffer ainda está enchendo; em regime contínuo ele fica completo.

## Como ele separa movimento de ruído

Uma câmera comprimida gera dois tipos de "mudança" que não são movimento: o ruído de bloco da
compressão e um pequeno pulo visual a cada keyframe (nesta câmera, a cada 2 segundos no substream).
Um detector ingênuo dispararia nesses picos o tempo todo. Para evitar isso:

- A análise roda em baixa taxa de quadros, com a imagem reduzida, em tons de cinza e com leve blur.
  Isso derruba o ruído de compressão e encolhe o pulo dos keyframes.
- O evento só é confirmado quando a pontuação passa do limiar por vários quadros seguidos. O pulo de
  keyframe é um quadro isolado, então é ignorado; movimento real se sustenta por vários quadros.
- Depois de confirmar, o detector espera o cooldown antes de registrar o próximo evento, para não
  encher o log com um movimento único e longo.

Na calibração com esta câmera, a cena parada ficou abaixo de 0.25 (com picos de keyframe isolados),
e o movimento real passou de 0.3 de forma sustentada. Por isso os padrões abaixo.

## Ajustes

Tudo por variável de ambiente, sem editar o script:

| Variável | Padrão | O que faz |
|----------|--------|-----------|
| `MOTION_DIR` | `../../recordings/eventos` | pasta dos eventos |
| `MOTION_THRESHOLD` | `0.30` | limiar da pontuação de movimento |
| `MOTION_FPS` | `4` | quadros por segundo analisados |
| `MOTION_MIN_HITS` | `2` | quadros seguidos acima do limiar para confirmar |
| `MOTION_COOLDOWN` | `10` | segundos de espera entre eventos |
| `MOTION_SNAPSHOT` | `1` | `1` salva um jpg por evento, `0` não salva |
| `MOTION_CLIP` | `0` | `1` grava um clipe de vídeo por evento, `0` não |
| `MOTION_PREROLL` | `6` | segundos de vídeo antes do movimento, no clipe |
| `MOTION_POSTROLL` | `6` | segundos de vídeo depois do movimento, no clipe |

Exemplos:

```bash
# mais sensível (dispara com menos movimento)
MOTION_THRESHOLD=0.20 ./src/pc/camera-motion.sh

# menos sensível e sem snapshots, só o log
MOTION_THRESHOLD=0.45 MOTION_SNAPSHOT=0 ./src/pc/camera-motion.sh

# clipe com janela maior (10s antes, 8s depois)
MOTION_CLIP=1 MOTION_PREROLL=10 MOTION_POSTROLL=8 ./src/pc/camera-motion.sh
```

Se estiver pegando movimento demais (galho ao vento, sombra), suba o `MOTION_THRESHOLD` ou o
`MOTION_MIN_HITS`. Se estiver perdendo movimento real, baixe o `MOTION_THRESHOLD`.

## Limitações

- Sem o modo clipe, o snapshot é capturado em uma segunda conexão RTSP curta, então chega cerca de 1
  a 2 segundos depois do início do movimento. No modo clipe o snapshot sai do próprio clipe, sem
  segunda conexão, mas só depois do pós-roll e da montagem.
- Em Wi-Fi com latência alta há perda de pacotes, o que pode gerar pontuações espúrias. O limiar e o
  `MOTION_MIN_HITS` absorvem a maior parte.
- O clipe usa o mesmo stream da detecção (o substream, por padrão), então sai em 640x360. Para clipes
  em 720p, rode com `main`, ao custo de uma análise mais pesada.
- O buffer circular em `recordings/eventos/.buffer/` é sobrescrito em ciclo e fica limitado a poucos
  MB. Ele não é limpo ao sair; o próprio ciclo mantém o tamanho sob controle.

## Veja também

- [painel.md](painel.md) - ligar a detecção por um botão, sem terminal.
- [gravador.md](gravador.md) - gravação contínua, para rodar em paralelo.
- [servico.md](servico.md) - deixar a detecção subindo sozinha no boot.
- [Índice da documentação](README.md)
