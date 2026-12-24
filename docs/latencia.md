# Latência

Objetivo do método 1: baixar a latência a ponto de usar a câmera de segurança como webcam.

## De onde vem o atraso

O atraso que se vê no app ("mostro algo e só depois aparece na tela") vem de dois lugares —
e nenhum deles é "defeito" da câmera, que codifica rápido:

1. **App / nuvem Yoosee** — assistindo pelo app, o vídeo muitas vezes sobe para um servidor
   e volta (P2P/nuvem). Sozinho, adiciona de **1 a 3 segundos**. É o maior vilão.
2. **Buffer do player** — qualquer player segura alguns quadros antes de exibir. Dá para
   mandar ele **não** segurar.

## A solução

Trocar o caminho "câmera → nuvem → app" pelo caminho direto **"câmera → rede local → player"**,
com o player em modo de baixa latência. Resultado típico: de ~2–3 s para **menos de 0,5 s**.

As camadas de ganho, da maior para a menor:

| Ação | Ganho | Mexe na câmera? |
|------|-------|-----------------|
| Assistir **RTSP local** em vez do app | 🔥 grande | Não |
| Usar o **substream** (`/onvif2`, menor) | médio | Não |
| Player em **modo low-latency** (sem buffer) | médio | Não |
| **UDP** em vez de TCP | pequeno (e aqui é obrigatório) | Não |
| Ajustar **GOP/keyframe** no encoder | pequeno/médio | **Sim** (root) |

O firmware (root) só entra para o último retoque — reduzir o GOP acelera o **início** e a
**recuperação** após perda de pacote, mas quase não muda o atraso contínuo. Dado o risco no
chip Anyka, **não compensa** só por latência.

## Comando de referência (menor latência)

```bash
mpv --profile=low-latency --no-cache --untimed --rtsp-transport=udp \
    rtsp://<IP>:554/onvif2
```

No Linux, o decode por hardware (VA-API) entra sozinho quando disponível, reduzindo CPU.

## Medições reais (câmera de referência)

Capturado do stream local via UDP:

- **Principal (`onvif1`):** 1280×720, ~14,2 fps, keyframe a cada ~4 s (GOP 60)
- **Substream (`onvif2`):** 640×360, ~14,4 fps, keyframe a cada ~2 s (GOP 30)
- Reprodução contínua no `mpv` com **0 quadros atrasados** e decode por hardware (VA-API)

Para menor latência, prefira o **substream**: menor resolução decodifica mais rápido e o
keyframe mais frequente faz a imagem iniciar/recuperar mais cedo.
