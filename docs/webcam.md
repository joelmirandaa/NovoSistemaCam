# Método 1: webcam virtual

Transforma a câmera de segurança numa webcam comum do sistema, usável em Zoom, Meet, OBS e
qualquer app que liste webcams. O vídeo vem do RTSP local, então não passa pela nuvem.

No Linux isso usa o `v4l2loopback`, um módulo do kernel que cria um dispositivo de vídeo falso
(`/dev/videoN`). O script alimenta esse dispositivo com o stream da câmera.

## Pré-requisitos

```bash
sudo apt install -y ffmpeg v4l2loopback-dkms v4l-utils
```

Carregue o módulo criando a webcam virtual:

```bash
sudo modprobe v4l2loopback card_label="NovoSistemaCam" exclusive_caps=1
```

O `exclusive_caps=1` faz os apps reconhecerem o dispositivo como uma câmera de verdade.

## Uso

```bash
./src/pc/camera-webcam.sh          # stream principal 720p (recomendado para webcam)
./src/pc/camera-webcam.sh sub      # substream 360p (menos CPU, menor latência)
```

O script acha a câmera na rede pelo MAC e descobre sozinho o `/dev/videoN` criado pelo módulo.
Depois é só abrir o app de vídeo e escolher a câmera chamada NovoSistemaCam.

Se quiser apontar o dispositivo na mão:

```bash
./src/pc/camera-webcam.sh main /dev/video10
```

## Carregar o módulo no boot (opcional)

Para a webcam virtual existir sempre, sem rodar o `modprobe` toda vez:

```bash
echo v4l2loopback | sudo tee /etc/modules-load.d/v4l2loopback.conf
echo 'options v4l2loopback card_label="NovoSistemaCam" exclusive_caps=1' | sudo tee /etc/modprobe.d/v4l2loopback.conf
```

## Problemas comuns

- O app não mostra a câmera: confirme que o módulo está carregado (`v4l2-ctl --list-devices`) e
  que o script está rodando (ele fica em primeiro plano enviando o vídeo).
- Imagem travada ou app não abre: alguns apps exigem `exclusive_caps=1`. Recarregue o módulo com
  essa opção (`sudo modprobe -r v4l2loopback` e carregue de novo).
- Latência: use o substream (`sub`). Veja [latencia.md](latencia.md) para os detalhes.

## Veja também

- [painel.md](painel.md) - ligar a webcam por um botão, sem terminal.
- [latencia.md](latencia.md) - por que o substream tem menos atraso.
- [Índice da documentação](README.md)
