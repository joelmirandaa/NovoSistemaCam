# Latência

Objetivo do método 1: baixar a latência a ponto de usar a câmera de segurança como webcam.

## De onde vem o atraso

O atraso que se vê no app, quando algo acontece e só depois aparece na tela, vem de dois lugares.
Nenhum deles é falha da câmera, que codifica rápido.

1. App e nuvem Yoosee. Assistindo pelo app, o vídeo muitas vezes sobe para um servidor e volta
   (P2P/nuvem). Sozinho, isso adiciona de 1 a 3 segundos. É a maior fonte de atraso.
2. Buffer do player. Qualquer player segura alguns quadros antes de exibir. Dá para configurar o
   player para não segurar.

## A solução

Trocar o caminho "câmera, nuvem, app" pelo caminho direto "câmera, rede local, player", com o player
em modo de baixa latência. O resultado típico cai de cerca de 2 a 3 segundos para menos de 0,5 segundo.

As camadas de ganho, da maior para a menor:

| Ação | Ganho | Mexe na câmera? |
|------|-------|-----------------|
| Assistir RTSP local em vez do app | grande | não |
| Usar o substream (`/onvif2`, menor) | médio | não |
| Player em modo low-latency (sem buffer) | médio | não |
| UDP em vez de TCP | pequeno, e aqui é obrigatório | não |
| Ajustar GOP/keyframe no encoder | pequeno a médio | sim (root) |

O firmware (root) só entra no último retoque. Reduzir o GOP acelera o início e a recuperação após
perda de pacote, mas quase não muda o atraso contínuo. Dado o risco no chip Anyka, não compensa só por
latência.

## Comando de referência (menor latência)

```bash
mpv --profile=low-latency --no-cache --untimed --rtsp-transport=udp \
    rtsp://<IP>:554/onvif2
```

No Linux, o decode por hardware (VA-API) entra sozinho quando disponível, reduzindo o uso de CPU.

## Medições reais (câmera de referência)

Capturado do stream local via UDP:

- Principal (`onvif1`): 1280x720, cerca de 14,2 fps, keyframe a cada 4 segundos (GOP 60)
- Substream (`onvif2`): 640x360, cerca de 14,4 fps, keyframe a cada 2 segundos (GOP 30)
- Reprodução contínua no `mpv` com zero quadros atrasados e decode por hardware (VA-API)

Para menor latência, prefira o substream. A resolução menor decodifica mais rápido e o keyframe mais
frequente faz a imagem iniciar e recuperar mais cedo.

## USB: ideia futura para latência quase zero

Em teoria, expor a câmera como webcam USB (UVC) daria latência quase zero, por cortar a rede e o RTSP.
Na prática esta câmera não tem entrada USB de dados, e o ganho sobre o que já temos seria pequeno: o
método 1 pela rede já fica abaixo de 0,5 segundo. Por isso o USB fica como upgrade futuro, com solda e
root. Os detalhes estão em [hardware.md](hardware.md).

## Veja também

- [acesso-rtsp.md](acesso-rtsp.md) - as URLs e por que só UDP funciona.
- [webcam.md](webcam.md) - onde a baixa latência mais importa.
- [Índice da documentação](README.md)
