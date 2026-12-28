# Regras para assistentes de código

- Só faça commit, push, build ou gravação no aparelho com pedido explícito.
- Nunca faça commit de logs, diagnósticos, `vendor_boot.img`, blobs ou saídas de
  build. Os diagnósticos contêm o número de série do aparelho.
- Não aponte `preloader_raw_*` direto para `mmcblk0boot0` ou `mmcblk0boot1`.
- Não herde os makefiles completos do LineageOS nem dos vendor trees.
- Use `TW_*` em `BoardConfig.mk`, `OF_*` em `fox_lamu.mk` e `FOX_*` em
  `vendorsetup.sh`.
- Preserve os cabeçalhos SPDX e o `NOTICE`.
- Diga sempre se algo foi só analisado, compilado ou testado no aparelho.
- Antes de um commit, rode `bash tools/static_check.sh`.
