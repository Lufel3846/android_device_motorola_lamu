# Detalhes técnicos e limitações

## Montagem da imagem

O OrangeFox compila só o fragmento `recovery`. O restante vem do `vendor_boot`
stock: ramdisk da plataforma, módulos, DTB e cabeçalho. O kernel não é
recompilado.

Como o cabeçalho é o stock, `BOARD_KERNEL_CMDLINE` não tem efeito na imagem
final. O `vendorsetup.sh` altera a linha de comando em uma cópia da referência.
A imagem final não mantém a assinatura AVB da Motorola.

## Arquivos

| Caminho | Função |
|---|---|
| `BoardConfig.mk` | Arquitetura, partições, AVB e opções `TW_*` |
| `device.mk` | Pacotes e arquivos do ramdisk |
| `fox_lamu.mk` | Opções `OF_*` |
| `vendorsetup.sh` | Opções `FOX_*` e `vendor_boot` de referência |
| `preloader_dm/` | Expõe o preloader com o deslocamento correto |
| `recovery/root/` | Init, fstab, `twrp.flags` e manifesto VINTF |
| `prebuilt/` | DTB e módulo de touch |
| `tools/` | Preparação do build, checagens e diagnóstico |

## Preloader

As OTAs trazem um `preloader_raw`, que fica nas regiões `mmcblk0boot0` e
`mmcblk0boot1`. Cada região começa com o cabeçalho `EMMC_BOOT`, e o preloader só
começa em `0x800`.

O commit `a8d512d` apontava os nomes `preloader_raw_a/b` para o início das
regiões. Pelo código, uma OTA gravaria por cima do cabeçalho, com risco de o
aparelho não ligar mais. O `lamu_preloader_dm` cria os dispositivos a partir de
`0x800` e não expõe uma região com cabeçalho desconhecido.

A correção ainda não foi testada no aparelho.

## Touch

O `chipone_tddi.ko` e o firmware ficam no ramdisk para o touch não depender da
ROM. O init carrega o módulo com `insmod`, porque a `libmodprobe` recusa módulos
ausentes do `modules.dep` stock.

Carregue só esse driver: outros drivers de touch ocupam o mesmo nó SPI. Unidades
com outro painel de touch não são atendidas.

## Boot control

A troca de slot e o sideload usam o HAL AIDL genérico do AOSP, que depende do
manifesto VINTF e do SELinux permissivo. Diferente do HAL da MediaTek, ele não
altera a região de boot do eMMC.

## SELinux

`androidboot.selinux=permissive` fica no `vendor_boot`, então também chega ao
boot normal. ROMs `userdebug` podem obedecer a ele e rodar em modo permissivo.
Confira na ROM com `adb shell getenforce`.

## Outras limitações

- **`/data` criptografado:** faltam KeyMint, Gatekeeper e TEE (Trustonic).
- **MTP:** desativado, porque ao iniciar derrubava o ADB.
- **Tela:** desenhada por software e limitada a 30 FPS para reduzir o calor. O
  desligamento automático está desativado por causa de um defeito de tela branca.
- **Temperatura:** vem de `thermal_zone7`; o número da zona pode mudar com outro
  firmware.
- **ROM completa por sideload:** pode consumir as partições do slot de origem.

## Arquivos em `prebuilt/`

Os dois vêm do firmware `VVTAS35.51-158-2`; os hashes estão em `SHA256SUMS`.

- `dtb.img`: DTB do `vendor_boot`. Não é código aberto.
- `chipone_tddi.ko`: driver GPL extraído de `vendor_dlkm`.
