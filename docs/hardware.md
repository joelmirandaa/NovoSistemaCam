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

## Veja também

- [acesso-rtsp.md](acesso-rtsp.md) - como falar com o stream desta câmera.
- [cartao-sd.md](cartao-sd.md) - os métodos de root que dependem deste chip.
- [Índice da documentação](README.md)
