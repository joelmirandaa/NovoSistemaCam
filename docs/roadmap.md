# Roadmap

O projeto avança **do fácil para o avançado** — do lado do PC (sem risco, já funciona) para
o lado da câmera (root, risco, pesquisa). A base continua funcionando a cada etapa.

## Os 4 métodos e onde cada um roda

```
                      NovoSistemaCam
                            │
        ┌───────────────────┴───────────────────┐
   🖥️ LADO DO PC                          📷 LADO DA CÂMERA
   (rede / RTSP, sem root)                (dentro da câmera, via cartão SD, root)
        │                                        │
   ┌────┴─────┐                          ┌───────┴────────┐
   1. Webcam   2. Gravar no PC            3. Sistema        4. Gravar no
   sem latência   (NVR)                      sobreposto        cartão (standalone)
```

## Fases

### Fase 1 — Lado do PC (atual)
- [x] Mapear e documentar o acesso RTSP
- [x] **Método 1:** visualizador de baixa latência (`src/pc/camera-view.sh`)
- [ ] Método 1: webcam virtual via `v4l2loopback` (usável em Zoom/Meet/OBS)
- [ ] **Método 2:** gravador no PC
  - [ ] Gravação contínua em blocos (ex: 10 min)
  - [ ] Retenção automática por espaço em disco
  - [ ] Apagar / desapagar (lixeira, não apaga de verdade)
  - [ ] Salvar / não salvar (marcar trecho como protegido)
  - [ ] (opcional) Gravar só com detecção de movimento

### Fase 2 — Lado da câmera (pesquisa)
- [ ] Provar o **SD-autorun** nesta câmera (ganhar root sem solda)
- [ ] Backup completo do firmware original (anti-brick)
- [ ] **Método 3:** sistema próprio rodando na câmera (overlay)
- [ ] **Método 4:** gravação standalone no cartão
- [ ] (resgate) Acesso serial UART documentado

## Decisões de arquitetura

- **Armazenamento primário = PC.** O cartão enche rápido (~3 dias); um HD de 500 GB–1 TB
  grava muito mais, aproveita hardware existente e dispensa a nuvem paga. Trade-off: o PC
  precisa estar ligado para gravar (o método 4 cobre o caso sem PC).
- **Overlay, não substituição.** No lado da câmera, rodamos software por cima do firmware
  de fábrica — mais seguro que reescrever o firmware inteiro.
- **PC primeiro.** Os métodos 1 e 2 não têm risco e funcionam em qualquer câmera com RTSP;
  por isso vêm antes do trabalho de root.
