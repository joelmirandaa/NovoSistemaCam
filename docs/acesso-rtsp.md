# Acesso ao stream (RTSP)

Como acessar o vídeo da câmera diretamente pela rede local, sem o app nem a nuvem.

## Resumo

A câmera expõe um servidor RTSP na porta 554, aberto e sem senha na rede local. É isso que torna
possível todo o lado do PC (métodos 1 e 2) sem precisar mexer na câmera.

Como está sem senha, qualquer dispositivo na mesma rede consegue assistir. Para fechar, use senha no
app Yoosee ou bloqueie a porta 554 no roteador para clientes não autorizados.

## Portas abertas

A varredura TCP completa encontrou apenas duas portas:

| Porta | Serviço |
|-------|---------|
| 554 | RTSP (o vídeo) |
| 5000 | Serviço proprietário Yoosee/Gwell |

Os serviços sobem cerca de 30 a 60 segundos depois do boot. Logo após ligar, as portas podem aparecer
fechadas por um tempo.

## URLs dos streams

| Stream | URL | Resolução | FPS | Keyframe (GOP) | Áudio |
|--------|-----|-----------|-----|----------------|-------|
| Principal | `rtsp://<IP>:554/onvif1` | 1280x720 | 15 | a cada ~4s (60 frames) | PCMA 16 kHz |
| Secundário | `rtsp://<IP>:554/onvif2` | 640x360 | 15 | a cada ~2s (30 frames) | sem áudio |

Codec de vídeo: H.264, perfil Main. Outros caminhos (`/live/ch0`, `/11`, `/12`, `/`) caem no stream
principal.

## Só funciona por UDP

Esta câmera não faz RTSP sobre TCP corretamente. Os clientes reclamam de
`Nonmatching transport in server reply`. Use sempre o transporte UDP, que também é o de menor latência.

```bash
# funciona:
ffmpeg -rtsp_transport udp -i rtsp://<IP>:554/onvif2 ...
mpv  --rtsp-transport=udp rtsp://<IP>:554/onvif2
```

O GStreamer (`rtspsrc`) não consegue negociar com este servidor. O `ffmpeg` e o `mpv` via UDP
funcionam.

## Descobrir o IP (ele muda)

O IP muda por DHCP a cada reboot. Para achar pelo MAC:

```bash
# popula a tabela ARP varrendo a sub-rede e filtra pelo MAC da câmera
for i in $(seq 1 254); do ping -c1 -W1 192.168.1.$i >/dev/null 2>&1 & done; wait
ip neigh | awk '/c0:4b:24:f4:28:b5/{print $1; exit}'
```

É o que o `src/pc/camera-view.sh` faz automaticamente.

## Observação

A câmera aceita poucas sessões RTSP simultâneas. Ao usar o stream no PC, feche a visualização ao vivo
no app Yoosee para evitar que uma sessão derrube a outra.

## Veja também

- [latencia.md](latencia.md) - como baixar o atraso usando este stream.
- [hardware.md](hardware.md) - a câmera que expõe esse RTSP.
- [Índice da documentação](README.md)
