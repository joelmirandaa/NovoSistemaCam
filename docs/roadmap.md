# Roadmap

O projeto avança do fácil para o avançado. Começa pelo lado do PC, sem risco e já funcionando, e segue
para o lado da câmera, que envolve root, risco e pesquisa. A base continua funcionando a cada etapa.

## Os 4 métodos e onde cada um roda

```
                      NovoSistemaCam
                            |
        +-------------------+-------------------+
   Lado do PC                            Lado da câmera
   (rede / RTSP, sem root)               (dentro da câmera, via cartão SD, root)
        |                                        |
   +----+-----+                          +-------+--------+
   1. Webcam   2. Gravar no PC            3. Sistema        4. Gravar no
   sem latência   (NVR)                      sobreposto        cartão (standalone)
```

## Fases

Fase 1, lado do PC (atual):

- [x] Mapear e documentar o acesso RTSP
- [x] Método 1: visualizador de baixa latência (`src/pc/camera-view.sh`)
- [x] Método 1: webcam virtual via `v4l2loopback` (usável em Zoom/Meet/OBS)
- [x] Método 2: gravador no PC
  - [x] Gravação contínua em blocos (por exemplo, 10 minutos)
  - [x] Retenção automática por espaço em disco
  - [x] Apagar e desapagar (lixeira, não apaga de verdade)
  - [x] Salvar e não salvar (marcar trecho como protegido)
  - [x] Rodar como serviço (auto-start no boot, retenção por timer)
  - [x] Opcional: detecção de movimento (registra evento e snapshot)
  - [x] Opcional: gravar o clipe de vídeo do movimento, com pré-roll
- [x] Painel clicável em janela única, com vídeo ao vivo embutido (`src/pc/camera-gui.py`)

Fase 2, lado da câmera (pesquisa). Guia em [cartao-sd.md](cartao-sd.md):

- [ ] Provar o SD-autorun nesta câmera (ganhar root sem solda)
- [ ] Backup completo do firmware original (anti-brick)
- [ ] Método 3: sistema próprio rodando na câmera (overlay)
- [ ] Método 4: gravação standalone no cartão
- [ ] Resgate: acesso serial UART documentado

## Decisões de arquitetura

- Armazenamento primário no PC. O cartão enche rápido, cerca de 3 dias. Um HD de 500 GB a 1 TB grava
  muito mais, aproveita hardware existente e dispensa a nuvem paga. O trade-off é que o PC precisa estar
  ligado para gravar. O método 4 cobre o caso sem PC.
- Overlay, não substituição. No lado da câmera, rodamos software por cima do firmware de fábrica, o que
  é mais seguro que reescrever o firmware inteiro.
- PC primeiro. Os métodos 1 e 2 não têm risco e funcionam em qualquer câmera com RTSP, por isso vêm
  antes do trabalho de root.

## Veja também

- [Índice da documentação](README.md)
