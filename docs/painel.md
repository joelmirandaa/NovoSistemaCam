# Painel clicável

Uma telinha que junta todas as funções do lado do PC em botões, sem precisar de terminal. Abre por
um atalho no menu de aplicativos, com dois cliques. Usa o `zenity` (já vem no GNOME).

## Instalar o atalho

```bash
./src/pc/install-panel.sh
```

Isso coloca o `NovoSistemaCam` no menu de aplicativos (e também um atalho "Camera Garagem (ao vivo)"
que abre direto a visualização). Procure por "NovoSistemaCam" e abra com dois cliques. Para remover:

```bash
./src/pc/install-panel.sh --remove
```

Se preferir, dá para abrir o painel direto, sem instalar o atalho:

```bash
./src/pc/camera-panel.sh
```

## O que o painel faz

| Botão | O que faz |
|-------|-----------|
| Ver ao vivo | abre a visualização de baixa latência (janela do player) |
| Webcam virtual | liga ou desliga a câmera como webcam (Zoom, Meet, OBS) |
| Gravar | liga ou desliga a gravação no PC, em blocos |
| Detecção de movimento | liga ou desliga, com clipe de vídeo por evento |
| Abrir gravações | abre a pasta das gravações no gerenciador de arquivos |
| Gerenciar gravações | salvar (proteger), mover para lixeira, restaurar, esvaziar, ver o vídeo |
| Status | mostra o diagnóstico (câmera online, IP, portas, espaço) |
| Serviços (systemd) | instalar e ligar ou desligar os serviços que sobem no boot |

A coluna "Estado" ao lado de Webcam, Gravar e Movimento mostra se cada um está ligado no momento.

## Duas formas de rodar as funções contínuas

As funções que ficam rodando (webcam, gravar, movimento) podem ser usadas de dois jeitos:

- **Pelos botões do painel:** ligam em segundo plano enquanto o painel (e a sua sessão) estiverem
  abertos. Bom para uso pontual: liga, usa, desliga.
- **Como serviço (seção Serviços):** sobem sozinhas no boot e reiniciam se a câmera cair. Bom para
  deixar gravando ou vigiando o tempo todo. Veja [servico.md](servico.md).

Use um ou outro para a mesma função, não os dois ao mesmo tempo, para não abrir duas gravações.

## Observações

- A câmera aceita poucas sessões RTSP ao mesmo tempo. Ver ao vivo, webcam e gravar são, cada um, uma
  sessão. Com gravar e movimento ligados, deixe o substream livre para assistir.
- A webcam virtual depende do módulo `v4l2loopback`. Se o botão avisar que não iniciou, prepare uma
  vez (veja [webcam.md](webcam.md)):

  ```bash
  sudo modprobe v4l2loopback card_label="NovoSistemaCam" exclusive_caps=1
  ```
