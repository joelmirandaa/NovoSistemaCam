# A câmera por dentro

Documentação do hardware da câmera usada como referência no projeto.

## Identificação

| | |
|---|---|
| Produto | Câmera de Segurança Inteligente Wi-Fi IP66 JT-8160 DURAWELL |
| App de fábrica | Yoosee (plataforma Gwell) |
| Tipo | PTZ (pan/tilt) interna, Wi-Fi |
| Placa | `ZN-V200+1346` |
| SoC | Anyka AK3918EN080 V200 |
| Firmware | `33.0.25` |
| Recursos | Cartão microSD, microfone, alto-falante, IR, motores pan/tilt |

## O SoC: Anyka AK3918

O cérebro da câmera é o Anyka AK3918EN080, um SoC comum em câmeras Wi-Fi baratas. Ele roda Linux,
o que é a chave para os métodos avançados (3 e 4) do projeto: dá para ganhar root e rodar software
próprio por cima do firmware de fábrica.

![SoC Anyka AK3918EN080 na placa](img/placa-soc-anyka.jpg)

Outros componentes visíveis na placa:

- ULN2803, driver que aciona os motores de pan/tilt (PTZ)
- Conectores MOTO-H e MOTO-V, motores horizontal e vertical
- Slot microSD, MIC e SPK (áudio bidirecional)
- Módulo Wi-Fi (placa-filha)

![Verso da placa e componentes](img/placa-verso.jpg)

## Situação do firmware aberto

Para o AK3918 não existe um firmware aberto pronto e maduro, ao contrário dos chips Ingenic, que são
suportados por [Thingino](https://github.com/themactep/thingino-firmware) e
[OpenIPC](https://github.com/OpenIPC/firmware). O suporte da família Anyka nesses projetos ainda é
parcial.

Por isso, a estratégia para os métodos 3 e 4 não é trocar o firmware, e sim ganhar root no firmware
de fábrica e rodar nosso software por cima (overlay). Caminhos conhecidos:

- SD-autorun: o firmware executa um script do cartão SD no boot (sem solda, menor risco)
- Serial UART: console direto do Linux/U-Boot pelos pinos TX/RX/GND (precisa soldar, serve de resgate)

Projetos de referência para esse chip:

- [MuhammedKalkan/Anyka-Camera-Firmware](https://github.com/MuhammedKalkan/Anyka-Camera-Firmware), testado em `AK3918v200EN080` (mesmo chip)
- [VGerris/Anyka_ak3918_hacking_journey](https://github.com/VGerris/Anyka_ak3918_hacking_journey)
- [DRodriq/sc49-anyka-ak3918-teardown](https://github.com/DRodriq/sc49-anyka-ak3918-teardown)

## Rede

- MAC: `c0:4b:24:f4:28:b5`
- IP: atribuído por DHCP e muda ao reiniciar. Recomendado reservar IP fixo por MAC no roteador. Os
  scripts do projeto contornam isso descobrindo o IP pelo MAC.

## Controle: motor, LED e infravermelho

Mover a câmera (os motores pan/tilt), ligar o LED e alternar o infravermelho não é possível pelo PC
hoje. Uma sondagem da câmera na rede mostrou apenas duas portas abertas: a 554 (RTSP, o vídeo) e a 5000
(o protocolo proprietário da Yoosee/Gwell, que não fala HTTP). Não há serviço ONVIF de controle: a
descoberta WS-Discovery não responde, e os nomes `onvif1`/`onvif2` são só rótulos dos streams, não um
serviço ONVIF de verdade.

Ou seja, a câmera só entrega vídeo para a rede. O comando de motor, LED e IR ela só aceita pelo app
Yoosee, por aquele protocolo fechado. Há dois caminhos para destravar esse controle, ambos trabalho de
verdade:

- Engenharia reversa da porta 5000: capturar o que o app Yoosee envia ao apertar as setas e o LED,
  descobrir o formato dos comandos e reproduzir do PC. Não precisa de root, mas o protocolo é fechado e
  pode ter handshake ou criptografia que inviabilizem.
- Root pelo cartão SD (método 3): com acesso ao Linux da câmera, controlar direto o driver de motor (o
  ULN2803) e o GPIO do LED/IR. É o caminho limpo e já previsto no projeto. Veja
  [cartao-sd.md](cartao-sd.md).

Quando existir um canal de controle, os botões (setas de mover e um botão de LED/IR) entram no painel.

O infravermelho, porém, já funciona sozinho. A câmera tem sensor de luz e liga o modo noturno (o IR)
automaticamente quando escurece, sem botão e sem controle nosso: basta apagar a luz do ambiente. O que
ainda falta destravar é o controle manual (forçar o IR, o LED e o motor ligar ou desligar na mão), que
cai nos dois caminhos acima.

## USB: upgrade futuro (com solda)

A câmera não tem entrada USB de dados: a porta de alimentação é só energia, como é comum nessas câmeras.
Por isso, usar a câmera como webcam USB (UVC) seria um upgrade de hardware: soldar uma plaquinha
adaptadora que exponha o barramento USB do SoC num conector USB de verdade.

No nível do chip é viável: o AK3918 suporta USB 2.0 nos modos host e device, então um dispositivo USB
(gadget) é possível. O que falta é tudo em volta:

- O firmware de fábrica não expõe webcam USB (UVC). Isso exigiria root (método 3), um módulo de kernel
  de UVC gadget e o programa de userspace que o configura.
- O conector físico: confirmar e soldar as linhas de dados do USB do SoC, que não saem num conector.

O ganho seria latência quase zero (sem rede, sem RTSP). Mas o método 1 pela rede já entrega menos de 0,5
segundo, então esse upgrade rende pouco perto do custo e do risco da solda. Fica como ideia para uma
atualização futura, depois do root, possivelmente combinada com o controle de motor e IR para uma webcam
que se move. Veja a visão em [cartao-sd.md](cartao-sd.md).

## Veja também

- [acesso-rtsp.md](acesso-rtsp.md) - como falar com o stream desta câmera.
- [cartao-sd.md](cartao-sd.md) - os métodos de root que dependem deste chip.
- [Índice da documentação](README.md)
