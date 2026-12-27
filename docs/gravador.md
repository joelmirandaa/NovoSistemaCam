# Método 2: gravador no PC (NVR)

Grava o vídeo da câmera no HD do PC, com muito mais fôlego que o cartão da câmera. Um HD de
500 GB a 1 TB guarda semanas ou meses, aproveita hardware que já existe e dispensa a nuvem paga.
O custo é que o PC precisa estar ligado para gravar.

Tudo usa o RTSP local, então não precisa de root nem de mexer na câmera.

## Pré-requisitos

```bash
sudo apt install -y ffmpeg
```

## Como o armazenamento é organizado

```
recordings/
├── novos/      gravações recentes (a retenção apaga os mais antigos daqui)
├── salvos/     protegidas; a retenção nunca apaga
└── lixeira/    apagadas, mas recuperáveis até esvaziar
```

A pasta `recordings/` fica fora do controle de versão (veja o `.gitignore`).

## Gravar

```bash
./src/pc/camera-record.sh          # stream principal 720p com áudio
./src/pc/camera-record.sh sub      # substream 360p, menos espaço
```

Grava em blocos de 10 minutos, com nome por data e hora (`2026-12-26_14-00-00.mp4`). O vídeo é
copiado sem recodificar (leve na CPU) e o áudio vira AAC para caber no arquivo `.mp4`.

Variáveis úteis:

- `REC_DIR` muda a pasta base das gravações
- `REC_SEGMENT_SECONDS` muda o tamanho do bloco (padrão 600)

## Retenção automática (o "loop" sem perder espaço)

Mantém a pasta `novos` abaixo de um limite, apagando os blocos mais antigos primeiro. Nunca toca
em `salvos`.

```bash
REC_MAX_GB=50 ./src/pc/camera-retention.sh
```

Para rodar sozinho a cada 10 minutos, um cron:

```
*/10 * * * * REC_MAX_GB=50 /home/joel-ubuntu/Downloads/camera/NovoSistemaCam/src/pc/camera-retention.sh
```

Variáveis:

- `REC_MAX_GB` limite da pasta `novos` em GB (padrão 50)
- `REC_MAX_KB` limite em KB, tem prioridade sobre o GB (útil para testes e ajuste fino)

## Gerenciar as gravações

```bash
./src/pc/camera-manage.sh list                      # ver tudo
./src/pc/camera-manage.sh save    2026-12-26_14-00-00.mp4   # proteger (não some na retenção)
./src/pc/camera-manage.sh unsave  2026-12-26_14-00-00.mp4   # tirar a proteção
./src/pc/camera-manage.sh trash   2026-12-26_14-00-00.mp4   # apagar de forma recuperável
./src/pc/camera-manage.sh restore 2026-12-26_14-00-00.mp4   # recuperar da lixeira
./src/pc/camera-manage.sh empty-trash                       # esvaziar a lixeira de vez
```

Isso cobre o que foi pedido: guardar no PC, apagar e desapagar, salvar e não salvar.

## Deixar gravando o tempo todo

Rode o `camera-record.sh` num terminal que fique aberto (ou configure como serviço do sistema) e
deixe o `camera-retention.sh` no cron. A câmera aceita poucas sessões RTSP ao mesmo tempo, então,
se também quiser assistir ao vivo, prefira o substream num dos lados para não derrubar o outro.

## Próximo passo possível

Gravar só quando houver movimento, para economizar ainda mais espaço. Veja [movimento.md](movimento.md).

## Veja também

- [painel.md](painel.md) - gravar e gerir por botões, sem terminal.
- [servico.md](servico.md) - deixar o gravador subindo sozinho no boot.
- [movimento.md](movimento.md) - gravar só com movimento, por evento.
- [Índice da documentação](README.md)
