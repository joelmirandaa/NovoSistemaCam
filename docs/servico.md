# Rodar o gravador sozinho (serviço)

Faz o gravador subir automático no login e a retenção rodar a cada 10 minutos, sem precisar
abrir terminal. Opcionalmente, também sobe a detecção de movimento. Usa serviços de usuário do
systemd, então não pede sudo para instalar.

## Instalar

```bash
./src/pc/install-service.sh main            # grava o stream principal (720p)
./src/pc/install-service.sh sub             # grava o substream (360p)
./src/pc/install-service.sh main --enable   # instala e ja ativa/inicia o gravador
./src/pc/install-service.sh main --enable --motion  # tambem ativa a deteccao de movimento
```

O instalador gera as units em `~/.config/systemd/user/` com o caminho certo dos scripts e
recarrega o systemd. Sem `--enable`, ele só deixa tudo pronto e mostra os comandos para ativar.

## Ativar e iniciar

```bash
systemctl --user enable --now novosistemacam-record.service
systemctl --user enable --now novosistemacam-retention.timer
```

Para também subir a detecção de movimento (registra eventos e clipes):

```bash
systemctl --user enable --now novosistemacam-motion.service
```

Para gravar mesmo com você deslogado (gravação 24h), rode uma vez:

```bash
sudo loginctl enable-linger "$USER"
```

## Acompanhar

```bash
systemctl --user status novosistemacam-record.service   # estado
journalctl --user -u novosistemacam-record.service -f    # log ao vivo
systemctl --user list-timers | grep novosistemacam       # proxima retencao
```

## Parar e remover

```bash
systemctl --user disable --now novosistemacam-record.service
systemctl --user disable --now novosistemacam-retention.timer
systemctl --user disable --now novosistemacam-motion.service
rm ~/.config/systemd/user/novosistemacam-*.{service,timer}
systemctl --user daemon-reload
```

## O que fica rodando

- `novosistemacam-record.service`: grava o stream em blocos (reinicia sozinho se a câmera cair)
- `novosistemacam-retention.timer`: dispara a retenção a cada 10 minutos
- `novosistemacam-retention.service`: a retenção em si (chamada pelo timer)
- `novosistemacam-motion.service` (opcional): detecção de movimento, com clipe por evento ligado

A unit de movimento usa o substream e grava clipe por evento (`MOTION_CLIP=1`). Para mudar o stream
ou os ajustes, edite `~/.config/systemd/user/novosistemacam-motion.service`.

Ajuste o limite de espaço com a variável `REC_MAX_GB` (veja [gravador.md](gravador.md)). Lembre
que a câmera aceita poucas sessões RTSP ao mesmo tempo: o gravador e a detecção de movimento já são
duas sessões, então, com os dois como serviço, deixe o substream livre para assistir ao vivo.

## Veja também

- [painel.md](painel.md) - instalar e ligar os serviços pela seção Serviços, sem terminal.
- [gravador.md](gravador.md) e [movimento.md](movimento.md) - o que cada serviço roda.
- [Índice da documentação](README.md)
