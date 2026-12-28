# OrangeFox Recovery para o Moto G15 (`lamu`)

Device tree **não oficial** do OrangeFox para o Motorola Moto G15.

| Item | Valor |
|---|---|
| Codinome | `lamu` (o assert também aceita `lamul`) |
| Plataforma | MediaTek MT6768 |
| Android de fábrica | 15 (API 35) |
| Base do OrangeFox | `fox_16.0` |
| Alvo de build | `twrp_lamu-bp2a-eng` |
| Onde fica o recovery | fragmento `recovery` do `vendor_boot` (header v4, A/B) |
| Firmware de referência | `VVTAS35.51-158-2` |

> Exige bootloader desbloqueado. Gravar um recovery pode deixar o aparelho sem
> iniciar. Tenha à mão o `vendor_boot` stock da **mesma versão** instalada.

## Estado

Última imagem testada no aparelho: commit `38f1aa0` (build21).

| Recurso | Estado |
|---|---|
| Boot, tela e ADB | Funciona |
| Touch Chipone | Funciona com uma ROM instalada |
| Touch sem ROM no `super` | Correção escrita, **falta testar** |
| Partições dinâmicas | Funciona |
| Troca de slot | Funciona |
| Formatar dados | Funciona |
| Nível da bateria | Funciona |
| Sideload de OTA completa | **Não use** até testar a correção do preloader |
| Descriptografia do `/data` | Não funciona |
| MTP | Desativado |
| Temperatura da CPU | Indisponível; o valor exibido é o da bateria |

**Imagens antigas:** não faça sideload com as compiladas a partir do commit
`a8d512d` sem o `lamu_preloader_dm`. Veja [Preloader](docs/TECNICO.md#preloader).

## Documentação

- [Compilar](docs/COMPILAR.md)
- [Instalar, testar e voltar ao stock](docs/INSTALAR.md)
- [Detalhes técnicos e limitações](docs/TECNICO.md)

Créditos e licenças: [NOTICE](NOTICE) e [LICENSE](LICENSE).
