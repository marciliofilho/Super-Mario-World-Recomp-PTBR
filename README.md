# Super Mario World PT-BR (recompilação nativa)

**Fork PT-BR** do [SuperMarioWorldRecomp](https://github.com/mstan/SuperMarioWorldRecomp),
de Matthew Stanley (`mstan`) — todo o crédito do framework e do port original é
dele. Este fork adiciona a tradução brasileira **Killer Skull v1.2** e os
ajustes de teclado para o jogador 1.

> **Uso pessoal e não comercial**, sob **PolyForm Noncommercial 1.0.0** (ver
> [`LICENSE`](LICENSE)). Nenhuma ROM, patch, save ou código gerado é
> distribuído neste repositório.

## Download (Windows x64)

Release: [`v0.15.14-ptbr`](https://github.com/marciliofilho/Super-Mario-World-Recomp-PTBR/releases/tag/v0.15.14-ptbr)
(base upstream **0.15.14**).

O zip contém apenas o executável, `assets/`, `mods/`, `config.ini`,
`keybinds.ini` e `LEIA-ME.txt` — **não** inclui ROM nem patch. Para jogar,
você precisa de:

1. ROM americana de *Super Mario World* (dump limpo, sem header).
2. Patch de tradução **Killer Skull v1.2** aplicado por você.

O resultado deve ter CRC32 `82B20638` e SHA-256
`f0bb0f4099f6192ed7cefeef5719e9c633d6c61f9b6279252ddf3af092f46dfa`.
Qualquer outra ROM é rejeitada na inicialização.

## Capturas (PT-BR)

![Mapa do mundo — Casa do Yoshi](docs/images/ptbr-mapa-casa-do-yoshi.png)

*Mapa do mundo com a tradução PT-BR.*

![Gameplay — Floresta da Ilusão](docs/images/ptbr-gameplay-floresta.png)

*HUD traduzido (TEMPO, vidas e itens) em português.*

![Introdução da história](docs/images/ptbr-intro-historia.png)

*Texto de abertura da história em português.*

## Controles (teclado)

```
A = A        S = B        D = X        W = Y
Q = L        R = R        Setas = direcional
Enter = Start             Right Shift = Select
```

## Estrutura deste fork

- branch `ptbr` — código do port com os ajustes PT-BR;
- [`PTBR.md`](PTBR.md) — notas do port;
- [`CREDITS.md`](CREDITS.md) — créditos completos e licença;
- [`docs/DIAGNOSTICO.md`](docs/DIAGNOSTICO.md) — diagnóstico técnico;
- [`tools/build.ps1`](tools/build.ps1) — pipeline reprodutível de build;
- [`tools/apply_ips.ps1`](tools/apply_ips.ps1) — aplicação do patch de tradução.

Para compilar do zero, veja a seção de build em
[`docs/DIAGNOSTICO.md`](docs/DIAGNOSTICO.md).

---

---

# Super Mario World

Native Super Mario World with adaptive widescreen, native simultaneous co-op,
MSU-1 music, Gameplay Diagnostics and the optional Captain Falcon controller.
The engine owns building, the launcher and release packaging.

```
python snesrecomp/tools/build_game.py --help
python snesrecomp/tools/package_game.py --help
```

Build dependencies are declared in `build-requirements.txt`. The shared build
bundles the Falcon asset extractor. Select the original supported Super Mario
World image in the launcher. For Falcon, select your supported Super Smash Bros.
image in Mods; the application extracts its required content automatically.
MSU-1 music is selected through its Mods resource picker.

Generation runs renderer hooks, native co-op hooks and guarded Falcon overrides,
in that order. Generated code and original game images stay outside Git.

Native co-op remains a mod in the ordinary executable. The older experimental
IPS co-op executable uses the same engine entry with `--metadata title-coop.json`
and a separate build directory. Its CFG is assembled in the build tree and its
committed IPS is applied only to the in-memory cartridge. Its existing
widescreen limitation remains; this source migration does not qualify that mode.

## Acknowledgements

This port did not start from scratch. It stands on prior
reverse-engineering and emulation work, and we're grateful for it:

- **[IsoFrieze/SMWDisX](https://github.com/IsoFrieze/SMWDisX)** ÔÇö the
  Super Mario World disassembly used as the basis for this port. SMWDisX
  is the source of the symbol names, the RAM/variable map, and the
  per-bank function boundaries, and it serves as the differential
  conformance oracle for the recompiled output (see
  [`tools/smwdisx_compare.py`](tools/smwdisx_compare.py) and the vendored
  `SMWDisX/` clone). SMWDisX in turn credits mikeyk's original 2013
  disassembly and loveemu's SPC700 sound-engine work.
- **[snesrev](https://github.com/snesrev)** (`snesrev/smw`,
  `snesrev/zelda3`) ÔÇö the runner and surrounding ecosystem were heavily
  based on the snesrev reverse-engineered ports: the "port the CPU code
  to C, emulate the rest of the silicon, verify against a reference
  emulator" model, the C runtime structure, and the SPC-image audio path.
- The C SNES hardware core under `snesrecomp/runner/src/snes/` derives
  from **[LakeSnes](https://github.com/elzo-d/LakeSnes)** (elzo-d), the
  emulator snesrev's projects vendor, with algorithms credited inline to
  **snes9x**.

See the [snesrecomp framework](https://github.com/mstan/snesrecomp)
README for the full framework-side attribution.


## License

For this project's code covered by the [PolyForm Noncommercial License](LICENSE),
[PERMISSIONS.md](PERMISSIONS.md) grants standing permission for voluntary
donations, sponsorships, and advertising revenue, including support for broader
development initiatives. Payment must not buy access to the software, games
built with it, or their updates, features, or game content, including early access.

Matthew Stanley has authority from the relevant copyright holders to grant
these permissions for the project's PolyForm-covered code. Third-party
components and code explicitly licensed under other terms retain those terms.

PolyForm Noncommercial 1.0.0. See `LICENSE`. Code in this repo is original
except where noted in **Acknowledgements** above; vendored dependencies under
`third_party/` (and the `SMWDisX/` disassembly clone) retain their own
licenses.

The SMW ROM and any data extracted from it are **not** in this
repo and are not licensed for redistribution.