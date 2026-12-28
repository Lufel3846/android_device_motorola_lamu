# Instalar, testar e voltar ao stock

## Antes

1. Desbloqueie o bootloader.
2. Tenha o `vendor_boot.img` stock da versão instalada no aparelho.
3. Confira a imagem compilada ([passo 6](COMPILAR.md#6-conferir-a-imagem-antes-de-gravar)).

O `vendor_boot` também é usado no boot normal do Android. O DTB e os módulos
desta tree são do `VVTAS35.51-158-2`; com outro firmware, a ROM pode não iniciar.

## Gravar

Com o aparelho no bootloader:

```bash
fastboot getvar current-slot
fastboot flash vendor_boot vendor_boot.img
fastboot reboot recovery
```

## Testar

```bash
adb shell 'ls -l /dev/block/by-name/preloader_raw_*'
adb shell 'grep chipone /proc/modules'
adb shell 'getprop init.svc.vendor.boot-default'
adb pull /tmp/recovery.log
```

- `preloader_raw_a` e `_b` devem apontar para um dispositivo `dm`, **nunca** para
  `mmcblk0boot0` ou `mmcblk0boot1`. Se não for assim, não faça sideload.
- `chipone_tddi` deve aparecer carregado.
- O serviço de boot deve estar `running`.

## Conferir o preloader

```bash
bash tools/check_preloader.sh
```

O script só lê. Ele copia as duas regiões de boot para o PC e confere os
cabeçalhos. Funciona no Linux e no macOS, com o recovery aberto ou com root na
ROM. Se o resultado não for `OK` nas duas, não troque de slot nem instale OTA.

## Voltar ao stock

```bash
fastboot flash vendor_boot vendor_boot-stock.img
```

## Relatar problemas

O `tools/device_diag.sh` coleta os logs. **Não publique a pasta gerada**: ela
contém o número de série do aparelho.
