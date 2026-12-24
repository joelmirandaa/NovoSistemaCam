# NovoSistemaCam

Sistema próprio para câmeras de segurança Wi-Fi — um substituto aberto para o app e a
nuvem de fábrica. A ideia é **sobrepor** um sistema nosso à câmera e ganhar controle total:
ver com baixa latência, gravar onde a gente quiser e, no nível avançado, rodar o sistema
dentro da própria câmera.

> Projeto de documentação aberta: cada etapa e descoberta técnica fica registrada em [`docs/`](docs/).

## Por que

As câmeras Wi-Fi baratas (tipo Yoosee/Anyka) são **presas ao app e à nuvem** do fabricante:
latência alta, armazenamento limitado ao cartão (que enche em poucos dias) e, muitas vezes,
mensalidade de nuvem. Este projeto usa o **stream RTSP local** da câmera para devolver esse
controle ao dono — sem depender da nuvem e, no lado do PC, sem nem mexer na câmera.

## Os 4 métodos

O sistema se divide em dois lados, conforme **onde o código roda**:

### 🖥️ Lado do PC — usa o RTSP pela rede, sem root, sem risco

| # | Método | O que faz | Status |
|---|--------|-----------|--------|
| 1 | **Webcam sem latência** | Expõe a câmera como webcam virtual (Zoom, Meet, OBS…) | 🟢 base pronta |
| 2 | **Gravar no PC (NVR)** | Gravação longa no HD, retenção automática, apagar/desapagar, salvar/não salvar | 🟡 em desenvolvimento |

### 📷 Lado da câmera — roda dentro da câmera via cartão SD, precisa root

| # | Método | O que faz | Status |
|---|--------|-----------|--------|
| 3 | **Sistema sobreposto** | Nosso sistema rodando dentro da câmera, entregue pelo cartão SD | 🔴 pesquisa |
| 4 | **Gravar no cartão (standalone)** | Grava 24h mesmo com o PC desligado | 🔴 pesquisa |

**Distinção-chave:** os métodos **1 e 2 rodam no PC** e puxam o vídeo pela rede — não tocam o
cartão e funcionam em **qualquer câmera com RTSP**. Os métodos **3 e 4 rodam dentro da câmera**,
carregados do cartão SD no boot — precisam de root e são específicos do chip (Anyka AK3918).

## Começando (método 1 — visualizador)

Pré-requisito: `mpv`.

```bash
sudo apt install -y mpv
```

Rode o visualizador (ele acha a câmera na rede sozinho, pelo MAC):

```bash
./src/pc/camera-view.sh        # substream 360p, menor latência
./src/pc/camera-view.sh main   # stream principal 720p
```

## Estrutura do repositório

```
NovoSistemaCam/
├── README.md            # este arquivo
├── docs/                # documentação técnica e do processo
│   ├── hardware.md      # a câmera por dentro (SoC Anyka, placa, PTZ)
│   ├── acesso-rtsp.md   # como acessar o stream (portas, URLs, specs)
│   ├── latencia.md      # análise e solução de latência
│   └── roadmap.md       # os 4 métodos e as fases do projeto
└── src/
    └── pc/              # código que roda no PC (métodos 1 e 2)
        ├── camera-view.sh         # visualizador de baixa latência
        └── Camera-Garagem.desktop # atalho clicável
```

## Status atual

- ✅ Acesso RTSP local mapeado e documentado
- ✅ Visualizador de baixa latência funcionando (método 1)
- 🚧 Gravador no PC (método 2) — próximo
- 🔬 Root via cartão SD (métodos 3 e 4) — fase de pesquisa

## Aviso

Projeto para uso em **equipamento próprio**. Mexer em câmeras de terceiros sem autorização
é ilegal. O acesso à câmera (root/firmware) tem risco de inutilizar o aparelho — os métodos
do lado do PC não têm esse risco.
