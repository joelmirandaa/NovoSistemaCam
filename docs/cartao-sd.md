# Métodos 3 e 4: dentro da câmera, pelo cartão SD

Os métodos 3 e 4 rodam software nosso dentro da própria câmera, carregado do cartão microSD no boot.
Diferente dos métodos 1 e 2 (que rodam no PC e só puxam o vídeo pela rede), aqui o código executa no
Linux da câmera, o que exige ganhar acesso de root.

> Status: fase de pesquisa. Ainda nao foi validado nesta camera (Anyka AK3918EN080 V200). Os blocos
> de codigo marcados como "a validar" sao o ponto que precisa de teste no hardware, com um cartao
> microSD na mao. Nao execute em uma camera que voce nao pode arriscar antes do backup do firmware.

## Por que o cartão SD

O SoC Anyka AK3918 roda Linux e, em muitos firmwares dessa família, o sistema executa no boot um
script que esteja num caminho conhecido do cartão SD (o chamado SD-autorun). Se isso valer para esta
câmera, dá para rodar software próprio sem soldar nada e sem reescrever o firmware: é um overlay por
cima do firmware de fábrica.

Se o SD-autorun não funcionar nesta câmera, o caminho alternativo é o console serial (UART) pelos
pinos da placa, que serve também de resgate. Veja [hardware.md](hardware.md).

## Pré-requisitos

- Um cartão microSD (de preferência um que você possa formatar e dedicar a testes).
- Acesso físico à câmera para inserir o cartão e reiniciar.
- Leitor de cartão no PC.
- Projetos de referência para este chip, listados em [hardware.md](hardware.md).

## Antes de tudo: backup do firmware (anti-brick)

Nenhum passo de root acontece antes de ter um backup completo do firmware original. É o que permite
voltar atrás se algo travar a câmera.

```
# a validar: comando de dump do firmware (via root obtido ou via UART/U-Boot)
```

Guarde o backup fora da câmera, em lugar seguro, antes de seguir.

## Passo 1: ganhar root pelo SD-autorun

A ideia é colocar no cartão o arquivo que o firmware procura no boot e fazer ele rodar um script
nosso. O nome e o caminho exatos do arquivo dependem do firmware desta câmera, e é o que precisa ser
descoberto e validado. O passo a passo pretendido:

1. Formatar o cartão em FAT32 no PC.
2. Gravar na raiz do cartão o arquivo de autorun que o firmware executa no boot (nome a validar).
3. Inserir o cartão na câmera e religar. No boot, o firmware roda o nosso script.
4. O script sobe um acesso (por exemplo telnet ou um shell de debug) e registra que rodou.
5. Do PC, conectar nesse acesso para confirmar o root.

Estrutura pretendida do cartão:

```
/ (raiz do cartão)
└── <arquivo-de-autorun>        a validar: nome/caminho que o firmware executa no boot
```

Conteúdo do script de autorun (o "código que vai no cartão"):

```sh
# a validar: script de autorun
# objetivo: subir um acesso (ex: telnet/ssh ou shell de debug) e logar que rodou,
# para confirmar que o SD-autorun funciona nesta camera antes de qualquer mudanca.
```

Como confirmar que funcionou:

```
# a validar: como verificar o acesso (ex: conectar na porta aberta pelo script)
```

## Passo 2 (método 3): sistema sobreposto na câmera

Com root confirmado e firmware salvo, o método 3 roda o nosso sistema por cima do firmware de fábrica:
captura, gravação e gestão feitas dentro da câmera.

```
# a validar: o que o overlay instala e inicia (binarios, servico de boot)
```

## Passo 3 (método 4): gravação standalone no cartão

O método 4 grava direto no cartão, 24 horas, mesmo com o PC desligado. É o caso de uso sem PC, que o
método 2 (gravar no PC) não cobre.

```
# a validar: como gravar em blocos no cartao e aplicar retencao no espaco do cartao
```

## Visão: juntar tudo numa webcam que se move

A meta de longo prazo é combinar os dois lados. Com root pelo cartão (o host), a câmera passa a aceitar
comandos nossos para os motores (pan/tilt), o LED e o infravermelho. Pela rede Wi-Fi, o PC já recebe o
vídeo e expõe a webcam virtual (método 1). Juntando os dois, a webcam do PC passa a também se mover e ter
IR controlável: dá para apontar a câmera, ligar o IR à noite e, mais à frente, fazer ela seguir o
movimento. O painel ganha as setas de mover e o botão de LED/IR assim que esse canal de controle existir.

Um passo além, de hardware, é o USB: soldar uma plaquinha adaptadora para expor um conector USB e usar a
câmera como webcam USB (UVC), com latência quase zero. É um upgrade futuro, com solda e root, e rende
pouco perto do que a rede já entrega. Os detalhes estão em [hardware.md](hardware.md).

## Resgate (se travar)

- Restaurar o firmware a partir do backup feito no início.
- Console serial (UART) pelos pinos TX/RX/GND para acessar U-Boot e o Linux. Veja
  [hardware.md](hardware.md).

## Veja também

- [hardware.md](hardware.md) - o chip, a placa e os caminhos de root (SD-autorun e UART).
- [roadmap.md](roadmap.md) - onde os métodos 3 e 4 entram no plano.
- [Índice da documentação](README.md)
