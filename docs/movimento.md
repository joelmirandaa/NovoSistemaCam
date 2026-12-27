# Detecção de movimento

Item opcional do método 2. Em vez de olhar o vídeo o tempo todo, o detector observa o stream e
registra um evento quando algo se mexe na cena, salvando um snapshot do momento. É leve: não
recodifica nada e não grava vídeo contínuo. Para guardar o vídeo em paralelo, rode o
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

Deixe rodando em um terminal. `Ctrl+C` para parar.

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
| `MOTION_SNAPSHOT` | `1` | `1` salva um jpg por evento, `0` só registra no log |

Exemplos:

```bash
# mais sensível (dispara com menos movimento)
MOTION_THRESHOLD=0.20 ./src/pc/camera-motion.sh

# menos sensível e sem snapshots, só o log
MOTION_THRESHOLD=0.45 MOTION_SNAPSHOT=0 ./src/pc/camera-motion.sh
```

Se estiver pegando movimento demais (galho ao vento, sombra), suba o `MOTION_THRESHOLD` ou o
`MOTION_MIN_HITS`. Se estiver perdendo movimento real, baixe o `MOTION_THRESHOLD`.

## Limitações

- O snapshot é capturado em uma segunda conexão RTSP curta, então chega cerca de 1 a 2 segundos
  depois do início do movimento. É o quadro logo após o evento, não o primeiro exato.
- Em Wi-Fi com latência alta há perda de pacotes, o que pode gerar pontuações espúrias. O limiar e o
  `MOTION_MIN_HITS` absorvem a maior parte.
- O detector registra o evento e o snapshot; ele não grava o clipe de vídeo do movimento. Para ter o
  vídeo, rode o `camera-record.sh` em paralelo e cruze pelo horário do `motion.log`.
