# Painel clicável

Uma janela só, com a imagem ao vivo da câmera em cima e todas as funções do lado do PC em botões
embaixo. Clica e roda, sem terminal. Abre por um atalho no menu de aplicativos, com dois cliques.

A janela já abre mostrando a câmera ao vivo. Uma etiqueta no topo mostra o modo atual (ao vivo,
gravando, webcam, movimento) e um ponto verde ou vermelho indica se a câmera está online.

## Instalar o atalho

Pré-requisitos: `mpv`, `ffmpeg` e o GTK do Python.

```bash
sudo apt install -y mpv ffmpeg python3-gi gir1.2-gtk-3.0
```

Instale o atalho (sem sudo) e abra o `NovoSistemaCam` pelo menu de aplicativos:

```bash
./src/pc/install-panel.sh
```

Para remover o atalho: `./src/pc/install-panel.sh --remove`.

Se preferir, abra direto, sem instalar o atalho:

```bash
./src/pc/camera-gui.py
```

## O que a janela faz

Barra de botões embaixo:

| Botão | O que faz |
|-------|-----------|
| Ver ao vivo | volta a mostrar a câmera ao vivo na janela |
| Webcam | liga ou desliga a câmera como webcam (Zoom, Meet, OBS) |
| Gravar | liga ou desliga a gravação no PC, em blocos |
| Movimento | liga ou desliga a detecção, com clipe de vídeo por evento |
| Abrir gravações | abre a pasta das gravações no gerenciador de arquivos |
| Gerenciar | lista as gravações e permite salvar, mover para lixeira, restaurar e ver |
| Status | mostra o diagnóstico num painel lateral, sem sair da janela |
| Serviços | instalar e ligar ou desligar o que sobe sozinho no boot |

Os botões Webcam, Gravar e Movimento ficam destacados quando estão ligados. Gerenciar, Status e
Serviços abrem um painel lateral dentro da própria janela, que fecha no x, sem abrir outra tela.

## Duas formas de rodar as funções contínuas

- **Pelos botões:** ligam enquanto o painel estiver aberto. Bom para uso pontual.
- **Como serviço (botão Serviços):** sobem sozinhas no boot e reiniciam se a câmera cair. Bom para
  deixar gravando ou vigiando o tempo todo. Veja [servico.md](servico.md).

Use um ou outro para a mesma função, não os dois ao mesmo tempo, para não abrir duas gravações.

## Observações

- A janela embute o player na área de vídeo usando o X11 (Xwayland). O app já força isso sozinho;
  funciona tanto em sessão Xorg quanto Wayland.
- A câmera aceita poucas sessões RTSP ao mesmo tempo. Ver ao vivo, webcam e gravar são, cada um, uma
  sessão. Com várias ligadas de uma vez, pode faltar banda.
- A webcam virtual depende do módulo `v4l2loopback`. Se ele não estiver carregado, o botão Webcam
  oferece carregar na hora, pedindo a sua senha uma vez. Só é preciso ter o módulo instalado (veja
  [webcam.md](webcam.md)).
- O infravermelho liga sozinho no escuro (modo noturno automático da câmera), então a webcam enxerga
  no escuro sem nenhum botão. Controlar o IR, o LED e o motor na mão ainda não dá pelo PC, veja
  [hardware.md](hardware.md).
- Sem o GTK do Python, o atalho usa um painel simples por diálogos (`camera-panel.sh`, com `zenity`).

## Veja também

- [webcam.md](webcam.md), [gravador.md](gravador.md), [movimento.md](movimento.md) - as funções por trás dos botões.
- [servico.md](servico.md) - deixar as funções subindo sozinhas no boot.
- [Índice da documentação](README.md)
