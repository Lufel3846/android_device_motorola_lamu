# Compilar

Requisitos: Linux x86_64, cerca de 150 GB livres e 32 GB de RAM (a análise do
Soong chegou a usar 24 GB). Não compile como root.

Esta tree é para o `fox_16.0`. Ela não compila no `fox_12.1` sem um port.

Nos comandos, `FOX` é a pasta das fontes:

```bash
export FOX=~/fox_16.0
```

## 1. Baixar o OrangeFox

```bash
mkdir -p "$FOX" && cd "$FOX"
repo init --depth=1 -u https://gitlab.com/OrangeFox/Manifest.git -b fox_16.0
repo sync -c -j8 --no-clone-bundle --no-tags
```

## 2. Colocar a device tree e os blobs

A tree precisa ficar em `$FOX/device/motorola/lamu`. Depois:

```bash
cd "$FOX"
mkdir -p .repo/local_manifests
cp device/motorola/lamu/local_manifests/lamu.xml .repo/local_manifests/
GIT_LFS_SKIP_SMUDGE=1 repo sync -c -j8 --no-clone-bundle --no-tags
```

## 3. Adicionar o `vendor_boot` stock

```bash
mkdir -p device/motorola/lamu/stock
cp /caminho/vendor_boot.img device/motorola/lamu/stock/
sha256sum device/motorola/lamu/stock/vendor_boot.img
```

SHA-256 do `VVTAS35.51-158-2`:
`12212c6c27b8f21fb9c3f939bb169299d9a2cece250ccfbafbd19a733e501c26`

O arquivo fornece os módulos, o DTB e o ramdisk da plataforma. **Sem ele, a
imagem compila, mas não deve ser gravada.** A pasta `stock/` não vai para o Git.

## 4. Preparar as fontes

Repita depois de cada `repo sync`:

```bash
bash device/motorola/lamu/tools/prepare_build.sh
```

O script precisa terminar em `build workspace ready`, sem avisos `W:`.

## 5. Compilar

```bash
source build/envsetup.sh
lunch twrp_lamu-bp2a-eng
set -o pipefail
mka adbd vendorbootimage -j8 2>&1 | tee build.log
```

Resultado: `out/target/product/lamu/vendor_boot.img`.

Para recompilar, limpe antes o ramdisk anterior:

```bash
rm -rf out/target/product/lamu/{recovery,vendor_ramdisk} \
       out/target/product/lamu/obj/PACKAGING/{recovery,vendor_boot}_intermediates
```

## 6. Conferir a imagem antes de gravar

```bash
python3 device/motorola/lamu/tools/vendor_boot_info.py \
    --image out/target/product/lamu/vendor_boot.img --expect-header 4
```

Confira na saída:

- fragmento de plataforma com 6.857.817 bytes, como no stock; se tiver uns
  2,8 MB, o `vendor_boot` stock não foi usado e a imagem **não serve**;
- um fragmento `RECOVERY`;
- DTB com SHA-256 `e7ff73a6...`, igual ao de `prebuilt/SHA256SUMS`.

## Erros comuns

| Erro | Solução |
|---|---|
| Namespace ausente em `vendor/motorola` | Rode o `prepare_build.sh` |
| `could not make way for new symlink: root/vendor` | Rode o `prepare_build.sh` e limpe o ramdisk (passo 5) |
| Fragmento de plataforma pequeno | Confira `stock/vendor_boot.img` e rode o `prepare_build.sh` |
| `chipone firmware not found` | Falta o `repo sync` dos blobs (passo 2) |
| Falta de memória | Use um `-j` menor |
