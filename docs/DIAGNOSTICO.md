# Diagnóstico — Port nativo de Super Mario World (SNES) em PT-BR

Documento de referência do projeto. Registra o que foi verificado, o que foi
decidido e por quê.

Data: 2026-10-30

---

## 1. Objetivo

Rodar **Super Mario World** como executável nativo no Windows, sem emulador
externo, com a **tradução PT-BR do Killer Skull v1.2** aplicada.

---

## 2. Estado inicial do ambiente

| Item | Antes | Agora |
|---|---|---|
| Git | ausente | 2.56.0.4 |
| Python | só stub da Microsoft Store | 3.12.10 (real) |
| Visual Studio / MSVC | ausente | VS 2022 Build Tools 17.14.44 |
| CMake | ausente | 3.31.6-msvc6 (via VS) |
| Rust | ausente | 1.99.1 (perfil minimal) |
| Node / Java / Ghidra | ausente | não necessário para este caminho |

Notas de instalação:

- O `winget` do Python cria o stub da Microsoft Store como `python` no PATH.
  Em Git Bash o stub "vence" — por isso `regen.sh` precisa de
  `PYTHON=/c/Users/.../Python312/python.exe`.
- O primeiro `rustup` instalou um toolchain corrompido (`missing manifest`).
  A reinstalação com `--profile minimal` resolveu (menos componentes para
  renomear; o erro era `os error 2/3` em rename de arquivos).


---

## 3. Matéria-prima

### 3.1 ROM original

```
D:\Games\Super Mario World (USA)\Super Mario World (USA).sfc
524.288 bytes (512 KB)  |  CRC32 B19ED489  |  LoROM (0x20)
RomSize 0x09  |  Chips 0x02 (ROM+RAM+battery)  |  checksum 0x5F25 + 0xA0DA = 0xFFFF
```

É o **SMW (USA) v1.0 stock**, exatamente o que o patch espera.

### 3.2 Patch de tradução

O `.rar` em `Downloads` **não contém ROM** — contém:

- `Super Mario World (K.S.)(Br) v1.2.ips` — 602.058 bytes, 1.585 registros
- `Leia-me.txt`

Autor: Killer Skull. Revisão: Wolfwood. Assembler: Denim.
Cobre textos, gráficos, acentuação e hacks de asm (`MARIO START!`, `TIME UP!`,
`GAME OVER`, `BONUS GAME`, `COURSE CLEAR`).

### 3.3 ARMADILHA: o patch tem header de copiadora

O IPS escreve até o offset `0x100200` e o header LoROM resultante fica em
`0x81C0` — não em `0x7FC0`. Isso prova que o patch foi gerado contra uma ROM
**com 512 bytes de header de copiadora (.smc)**.

Aplicar o IPS direto na `.sfc` limpa desloca tudo em `0x200` e produz uma
imagem inválida (o "header" cai no meio do código).

Procedimento correto (implementado em `tools/apply_ips.ps1`):

1. prefixar 512 bytes na ROM stock
2. aplicar o IPS (offsets relativos ao arquivo com header)
3. remover os 512 bytes do resultado

Resultado validado:

```
rom\smw-ptbr.sfc
1.048.576 bytes (1 MB exato)  |  CRC32 82B20638  |  LoROM (0x20)
RomSize 0x0A  |  Chips 0x02  |  checksum 0x8393 + 0x7C6C = 0xFFFF
Título "SUPER MARIOWORLD" preservado
```

---

## 4. O que a tradução realmente muda

Diff ROM traduzida × ROM stock, por banco LoROM de 32 KB:

| Banco | Offset | Bytes alterados | % |
|---|---|---|---|
| `$00:8000` | `0x000000` | 535 | 1,6% |
| `$01:8000` | `0x008000` | 9 | 0,0% |
| `$02:8000` | `0x010000` | 6 | 0,0% |
| `$03:8000` | `0x018000` | 1.517 | 4,6% |
| `$04:8000` | `0x020000` | 148 | 0,5% |
| `$05:8000` | `0x028000` | 1.682 | 5,1% |
| `$06:8000` | `0x030000` | 481 | 1,5% |
| `$07:8000` | `0x038000` | 0 | 0,0% |
| `$08:8000` | `0x040000` | 31.928 | 97,4% |
| `$09:8000` | `0x048000` | 31.726 | 96,8% |
| `$0A:8000` | `0x050000` | 31.831 | 97,1% |
| `$0B:8000` | `0x058000` | 30.388 | 92,7% |
| `$0C:8000` | `0x060000` | 0 | 0,0% |
| `$0D:8000` | `0x068000` | 156 | 0,5% |
| `$0E:8000` | `0x070000` | 694 | 2,1% |
| `$0F:8000` | `0x078000` | 2.148 | 6,6% |

**Leitura:**

- `$08`–`$0B` (~125.873 bytes) é o **Lunar Magic re-salvando dados de fase**.
  Conteúdo equivalente, bytes diferentes. Irrelevante para a tradução.
- Fora desses bancos, **só 7.376 bytes mudaram** — texto, fontes, tiles e
  alguns imediatos de asm.
- `$10`–`$1F` (região nova, 0x80000–0xFFFFF): ~101 KB não-vazios, área de
  expansão do Lunar Magic.

Conclusão: **o patch não é um ROM hack de jogo, é uma tradução.** Não há
mudança estrutural de layout que impeça recompilar.

---

## 5. Decisão de arquitetura

### Por que recompilar a ROM traduzida (e não usar o release pronto)

O `snesrecomp` compila o código 65816 **da ROM fornecida** e, em runtime, lê
gráficos/texto/níveis **direto da imagem da ROM**. Logo, compilar a partir da
ROM traduzida faz a tradução entrar "de graça", sem escrever nenhum mod.

Alternativa descartada: release pronto (gerado da ROM stock) + mod de
localização em runtime. Funcionaria, mas exigiria reimplementar a tradução
inteira como tabela de patches — trabalho muito maior e mais frágil.

### Modelo híbrido (o que "sem emulador" significa aqui)

```
código 65816 do SMW  ->  C nativo (recompilado)
PPU, APU/SPC700, DMA/HDMA, mappers  ->  emulados (core LakeSnes)
```

O executável **não precisa de emulador externo**, mas o hardware do SNES
continua emulado internamente. É o mesmo modelo do N64Recomp e do zelda3:
recompila-se a CPU, emula-se o silício. A PPU do SNES não tem fluxo de
instruções, então não é recompilável.

---

## 6. Pontos de integração identificados no código

### 6.1 Portão de identidade da ROM

`SuperMarioWorldRecomp/src/main.c`:

```c
static const uint32_t kSmwUsaCrc32 = 0xB19ED489u;
```

Precisa virar `0x82B20638u` (CRC32 da ROM traduzida). O launcher pula um
header SMC de 512 bytes antes de hashear, então a comparação é sobre o
conteúdo limpo.

### 6.2 Hash do catálogo de mods

`main.c` inicializa o runtime de mods com um SHA-256 da ROM base:

```c
snes_mod_runtime_initialize_c(SNES_MOD_CATALOG_ROOT, "super-mario-world-us",
    "0838e531fe22c077528febe14cb3ff7c492f1f5fa8de354192bdff7137c27f5b");
```

Os mods (widescreen adaptativo, MSU-1, co-op) assumem a ROM stock de 512 KB.
Para o primeiro port: **desabilitar mods** (`SNESRECOMP_ENABLE_MODS=OFF`) em
vez de tentar reconciliar o hash.

### 6.3 Pipeline de geração

`tools/regen.sh` **não valida a ROM**. Ele apenas lê `smw.sfc` da raiz do
repositório:

```bash
ROM="smw.sfc"
python snesrecomp/tools/v2_emit.py --rom "$GEN_ROM" ...
```

Ou seja: basta colocar a ROM traduzida como `smw.sfc` e rodar
`bash tools/regen.sh --stock`.

### 6.4 Backend de análise

O backend Python foi **aposentado**. O analisador nativo em Rust é o único
caminho; `--analysis-backend python` responde:

```
v2_emit.py: error: the Python analyzer was retired; the native analyzer is
the only one (drop --analysis-backend python)
```

Portanto Rust (via rustup) é dependência obrigatória, não opcional. A geração
funcionou com o perfil `minimal` (`rustc 1.99.1`).

### 6.5 Descobertas da execução real do pipeline

| Item | Detalhe |
|---|---|
| Identidade da ROM na geração | `recomp/disassembly-layout.json` declara `rom_sha256`. É o **único** portão: `materialize()`/`ingest()` leem os bytes de instrução da ROM fornecida, não do disassembly original. Basta trocar o hash. |
| Analisador | `SNESRECOMP_ANALYSIS_BACKEND=python` é rejeitado. Rust obrigatório. |
| `regen.sh` em Git Bash | `python` resolve para o stub da Microsoft Store; passar `PYTHON=/c/.../Python312/python.exe`. E `~/.cargo/bin` precisa estar no PATH. |
| Helper do Falcon | `SMW_BUNDLE_FALCON_CACHE_HELPER=ON` (padrão) faz o **configure** falhar exigindo `PIL` + `PyInstaller`. Desligar: `-DSMW_BUNDLE_FALCON_CACHE_HELPER=OFF`. |
| SDL3 | não há pacote instalado; o CMake compila SDL3 do source (`third_party`), então o build inicial é mais longo. |
| Caminho com acento | **O build falha** se o caminho do projeto tiver caractere não-ASCII. O MSVC grava o caminho do PCH na página de código ANSI e compila como UTF-8: `warning C4828` + `error MSB8084: Cannot transcode invalid UTF-8 JSON text` + `MSB6006 CL.exe exit 2`. Solução: compilar por uma junction ASCII (`C:\smw-ptbr`). |

### 6.6 Resultado da geração com a ROM traduzida

```
analysis: 8068 roots -> 8267 exact variants, 11327 edges
analysis: 3099 AOT-eligible, 5168 LLE-only
v2_emit: 8068 roots, 3099 exact AOT variants, 5168 LLE variants
v2_emit: 17 bank(s) emitted, 0 reused in 14.82s
=== Done (stock) ===
```

97 arquivos em `src/gen/`. **O analisador aceita a ROM de 1 MB sem
ajustes** — o risco maior do plano (§8) está eliminado.

---

## 7. Plano de execução

1. ~~Validar ROM stock~~ ✅
2. ~~Aplicar IPS e validar ROM traduzida~~ ✅
3. ~~Script de aplicação reproduzível~~ ✅ `tools/apply_ips.ps1`
4. Instalar toolchain (Git ✅, Python ✅, VS 2022 Build Tools ⏳)
5. `git clone --recurse-submodules` ✅ / em andamento
6. Copiar `rom/smw-ptbr.sfc` para `SuperMarioWorldRecomp/smw.sfc`
7. Trocar `kSmwUsaCrc32` para `0x82B20638u`
8. `bash tools/regen.sh --stock`
9. `cmake -S . -B build && cmake --build build --config Release`
10. Rodar e validar: boot → título → fase 1 → textos PT-BR

---

## 8. Riscos conhecidos

| Risco | Probabilidade | Mitigação |
|---|---|---|
| Analisador rejeitar ROM de 1 MB | média | `v2_emit.py` só precisa dos bancos configurados; testar e ajustar |
| Fronteiras de função deslocadas por edições de asm | baixa | só 7.376 bytes mudaram fora das fases; edições parecem ser imediatos de mesmo tamanho |
| Tripwires M/X disparando em código alterado | baixa | o runner cai no tier interpretador em vez de quebrar |
| Lunar Magic mudou encoding de fase | baixa | conteúdo é o mesmo; se der problema, usar a ROM stock + mod |
| Launcher exigir caminho específico | baixa | passar ROM por argumento / `rom.cfg` |

---

## 9. Nota legal

A ROM e o código gerado derivam de obra comercial. Uso **pessoal**, a partir
de dump próprio. Não redistribuir `rom/`, `src/gen/` nem os executáveis
gerados.

---

## 10. Resultado da execucao (build nativo concluido)

* Data: 30/10/2026.
* Executavel: `SuperMarioWorldRecomp/build/Release/SuperMarioWorldSNESRecomp.exe`
  (`ptbr-1.2`, 16.051.712 bytes) + `smw.sfc` ao lado.
* Validacao: `--benchmark 600` -> 299,8 fps; modo janela a 2x com audio ->
  ~50-54 fps estaveis; captura de tela da tela de selecao de jogador mostra
  `MARIO A/B/C .. VAZIO` e `APAGAR JOGO` (PT-BR confirmado). GameMode em
  frame 599 = `0x07` (titulo).

### 10.1 Ajustes para a ROM traduzida

* `src/main.c`: `kSmwUsaCrc32 = 0x82B20638u`; identidade do catalogo de mods
  = SHA-256 da ROM traduzida (mods desativados, nao-fatal).
* `recomp/disassembly-layout.json`: `rom_sha256` = `f0bb...dfa`.
* `tools/apply_renderer_hooks.py`: `LLE_COVERED_PCS = {0x029B0C, 0x029B12}`
  (sites dentro de `ProcessExtendedSprites`, rebaixado para LLE). Os outros 21
  sites permanecem obrigatorios.
* `src/mods/coop/coop_hooks.def`: 8 sites interiores redeclarados como
  `COOP_HOOK_INSIDE(pc, owner)`. Os 5 originais sao `0x00C569`, `0x00F2CD`,
  `0x02BAAF`, `0x05D83E`, `0x05D8B7`; o upstream 0.15.5 acrescentou
  `0x00A21B`, `0x00A28A` e `0x01F78A`, que tambem precisam ficar internos.
* `tools/apply_overrides.py`: detecta funcoes donas LLE-only e pula seus
  block patches com mensagem explicita. 4 patches do Falcon ficam inativos.

### 10.2 Causa-raiz da perda de AOT (246 funcoes)

A traducao repontou tabelas de ponteiros (ex.: `0x0084F1..0x008598`, 56
ponteiros de 3 bytes) e varios `JSL` para copias relocadas nos bancos
expandidos. Os bancos alvo nao tem `cfg`, logo o analisador rebaixa as
funcoes afetadas para LLE (correto funcionalmente, mais lento). AOT cai de
3.432 -> 3.099 variantes. Declarar os bancos `$06`/`$0E`/`$10`-`$1F` como
codigo nao recupera AOT (experimento `exp_banks.sh`).

### 10.3 Performance observada

* Headless `--benchmark 600`: 299,8 fps.
* Headless com audio `--benchmark-audio 600`: 513,7 fps.
* Janela a 2x com audio: ~50-54 fps (pacing de audio no Windows).

### 10.4 Limitacoes conhecidas

* Mods (widescreen, MSU-1, co-op) desativados.
* Helper de cache do Falcon desligado.
* 4 block patches do Falcon inativos.
* 2 sites do renderer cobertos apenas pelo interpretador.
* ROM, C gerado e binario nao devem ser redistribuidos (uso pessoal).

---

## 11. Sincronizacao com o upstream 0.15.5

* Data: 01/11/2026.
* Merge `74ab3e8` do upstream (`46b6d4f` + `f1c7b5b` + `6a5923e`) no branch
  `ptbr`; submodulo `snesrecomp` de `cc095ad4` para `90196539` (37 commits).
* Tag de seguranca: `pre-sync-20261101-1356`.
* Release: `v0.15.5-ptbr.2` (zip 6,81 MB).
* Validacao: build completo, boot headless com a ROM traduzida e
  `--benchmark 300` -> ~504 fps (exit 0).

### 11.1 Correcoes no `tools/build.ps1`

Dois problemas de ambiente apareceram nesta sincronizacao:

* **CMake nao encontrado.** O glob fixo exigia um nivel extra de pasta
  (`2022\*\*\Common7\...`), que nao existe no VS Build Tools atual. A
  descoberta agora usa `vswhere` (fonte oficial), com fallback para
  `Program Files`, `Program Files (x86)` e `PATH`.
* **`regen.sh` falhava com `cd: too many arguments`.** O caminho com acento
  era passado ao bash por variavel de ambiente; o Windows converte para a code
  page ANSI e o bash recebe bytes invalidos. O regen agora roda pela junction
  ASCII (`C:\smw-ptbr`), a mesma usada pelo MSVC.

---

## 12. Sincronizacao com o upstream 0.15.6

* Data: 07/11/2026.
* Merge `d6c17ed` do upstream (`9ff716d` + `2c52fbc`) no branch `ptbr`.
* Submodulos: `snesrecomp` `9019653` -> `dc877ce` (traz `recomp-net` e ICE) e
  `recomp-ui` `01bff94` -> `0c6a176`.
* Tag de seguranca: `pre-sync-20261107-1722`.
* Release: `v0.15.6-ptbr` (zip 7,17 MB).
* Validacao: build completo, boot headless e `--benchmark 300` -> ~524 fps.

### 12.1 Conflito unico em `src/main.c`

O upstream trocou o guard do bloco de netplay logo depois do ponto onde o port
insere o ajuste de teclado:

```c
if defined(RECOMP_LAUNCHER) && SNESRECOMP_NET    /* upstream 0.15.6 */
if defined(RECOMP_LAUNCHER) && defined(SMW_COOP_BUILD)  /* contexto antigo */
```

Resolucao: manter os **dois** lados — o `g_config.has_keyboard_controls |= 1`
(PT-BR) antes do `#if`, e adotar o guard novo `SNESRECOMP_NET`. Nenhum ajuste
do port foi descartado. As demais alteracoes PT-BR (CRC da ROM, SHA do catalogo
de mods e as mascaras de assentos) fundiram automaticamente.

### 12.2 Netplay no alvo principal

A 0.15.6 sempre inclui `src/smw_netplay_lobby.c` no alvo principal e chama
`snesrecomp_enable_recomp_net()`. `SMW_NETPLAY_ICE` fica `ON` por padrao, entao
o build agora compila `recomp-net` + `libjuice` (`juice-static.lib`,
`recomp_net.lib`, `recomp_launcher_netplay.lib`). Isso aumenta o executavel
(~16,05 MB em 0.15.5 -> ~17,30 MB em 0.15.6) e o tempo de build. Se algum dia
for preciso um build LAN-only, configurar `-DSMW_NETPLAY_ICE=OFF`.

---

## 13. Sincronizacao com o upstream c2fefa4

* Data: 08/11/2026.
* Merge `d8eab5d` do commit `c2fefa4` ("Add opt-in local diagnostic recordings
  and unattended launch guards") no branch `ptbr`, sem conflitos.
* Submodulo: `snesrecomp` `dc877ce` -> `ccfc129`.
* Tag de seguranca: `pre-sync-20261108-1800`.
* Release: `v0.15.6-ptbr.1` (zip 7,01 MB, sem capa do launcher).
* Validacao: build completo, boot headless e `--benchmark 300` -> ~505 fps.

### 13.1 Diagnostico/replay opt-in

O upstream adiciona `src/smw_replay.c`, `src/host_ui.h`, o mod
`super-mario-world.developer.diagnostics` e `tools/replay_diagnostic.py`. A
gravacao fica **desligada por padrao** (`enabled = false` no `state.toml`) e o
manifesto exige o SHA da ROM americana original (`0838e531...`), portanto o mod
e **inerte** com a ROM traduzida (`f0bb0f40...`) usada neste port.

### 13.2 Guardas de inicializacao nao interativa

`src/main.c` passa a suprimir dialogos quando roda headless, com benchmark,
script, replay ou `--no-launcher`. O merge nao tocou no ajuste de teclado
PT-BR nem no CRC da ROM.

### 13.3 CMake exige repositorio git

O novo bloco de build usa `git rev-parse HEAD` com
`COMMAND_ERROR_IS_FATAL ANY` para gravar a revisao do port e do framework no
replay. Compilar a partir de um zip sem `.git` falha no configure; use o clone
git (como o `tools/build.ps1` ja faz).

### 13.4 Capa do launcher removida

A `recomp/launcher/boxart.tga` (capa oficial do SNES, obra da Nintendo) foi
removida do repositorio e dos pacotes por direitos autorais. O `BOXART` e
opcional no CMake (`if(RUI_BOXART AND EXISTS ...)`) e o runtime trata a
ausencia, entao o launcher abre normalmente sem imagem de capa. Os binarios das
releases antigas `v0.15.5-ptbr` e `v0.15.5-ptbr.2` foram removidos pelo mesmo
motivo; apenas `v0.15.6-ptbr` (asset substituido) e `v0.15.6-ptbr.1` distribuem
zip, ambos sem a capa.

---

## 14. Sincronizacao com o upstream afc5850

* Data: 11/11/2026.
* Merge `34c01aa` do commit `afc5850` ("Fix native co-op sprite returns through
  the interpreter bridge") no branch `ptbr`, sem conflitos.
* Submodulo: `snesrecomp` `ccfc129` -> `3d73fa2`.
* Tag de seguranca: `pre-sync-20261111-2046`.
* Release: `v0.15.6-ptbr.2` (zip 7,01 MB, sem capa do launcher).
* Validacao: build do alvo principal, boot headless e `--benchmark 300` ->
  ~490 fps.

### 14.1 Correcao no bridge do interpretador

O unico commit novo do framework e `3d73fa26` ("Complete finite interpreter
owners after non-local guest returns"), que ajusta
`runner/src/snes/interp_bridge.c` (+23/-5) e adiciona regressao em
`tests/interp816/bridge_test.c` (+30). E a mesma camada usada pelos dois PCs
cobertos apenas pelo interpretador (`LLE_COVERED_PCS = {0x029B0C, 0x029B12}`) e
pelos patches Falcon pulados; nenhuma alteracao foi necessaria no port.

### 14.2 Escopo do merge

O commit upstream mexe **apenas** no ponteiro do submodulo `snesrecomp`. Nao ha
mudanca em `src/`, CMake, manifestos de mod ou configuracao; por isso o build
rodou com `-SkipRegen` (o C gerado nao muda).

---

## 15. Sincronizacao com o upstream v0.15.10

* Data: 20/11/2026.
* Merge `a41182b` do upstream **v0.15.10** (`8c280aa`, `666d1d0`, `4fe8596`,
  `72d7192`, `46525ab`) no branch `ptbr`, sem conflitos.
* Submodulo: `recomp-ui` `0c6a176` -> `2816a54`; `snesrecomp` permanece em
  `3d73fa2`.
* Tag de seguranca: `pre-sync-20261120-1345`.
* Release: `v0.15.10-ptbr` (zip 7,01 MB, sem capa do launcher).
* Validacao: build completo (regen + compilacao), boot headless e
  `--benchmark 300` -> ~478 fps.

### 15.1 Renderizador adaptativo (shooter loader)

O commit `666d1d0` corrige as continuacoes do loader de sprites no modo
adaptativo, nos dois modos de execucao. `tools/apply_renderer_hooks.py` passa a
exigir o site `shooter_tail` (bloco `02A8D8`, funcoes `SprXXX_LoadShooter_*` e
`ParseLevelSpriteList_*`), e `src/smw_renderer_hooks.c` implementa
`SmwRendererShooterTail`.

O merge preservou os dois lados do arquivo: o waiver
`LLE_COVERED_PCS = {0x029B0C, 0x029B12}` continua valendo e o novo
`shooter_tail` foi aceito no conjunto obrigatorio. O site foi encontrado no C
gerado a partir da ROM traduzida; nao foi necessario waiver novo.

### 15.2 Soda Lake e janela padrao

`46525ab` corrige telas corrompidas e crash de tela preta no Soda Lake com
Adaptive Widescreen. `4fe8596` muda o padrao de perfis novos para uma janela
1280x720; o `config.ini` do pacote foi atualizado de `WindowSize = Auto` para
`1280x720`. O `state.toml` continua entregando os mods desligados.

### 15.3 Diagnostico de controles

`8c280aa` adiciona o alvo `smw-controller-report` (SDL), os scripts
`tools/Collect-Controller-Diagnostics.ps1/.cmd` e `CONTROLLER_DIAGNOSTICS.md`,
com o bump do `recomp-ui` para `2816a54`. O executavel extra nao entra no
pacote de release deste port.

---

## 16. Sincronizacao com o upstream v0.15.11

* Data: 25/11/2026.
* Merge `37fe31f` do upstream **v0.15.11 + 3 commits** (`c424beb`, `4c7e337`,
  `ec862ec`, `cbbf35c`, `0a6ddb4`, `5e7eb47`, `7160687`) no branch `ptbr`,
  sem conflitos.
* Submodulo: `snesrecomp` `3d73fa2` -> `4348bdb` (122 commits).
* Tag de seguranca: `pre-sync-20261125-0947`.
* Release: `v0.15.11-ptbr` (zip 7,04 MB, sem capa do launcher).
* Validacao: build completo (regen + compilacao), boot headless e
  `--benchmark 300` -> ~380 fps.

### 16.1 Co-op em plataformas giratorias

Dois commits de gameplay entram no port: `c424beb` mantem riders e estado de
redesenho independentes em plataformas giratorias, e `4c7e337` reseta a
mascara de clipping de cada rider antes do passo nativo. O novo hook e
`COOP_HOOK(0x01C9EC)` (nao `COOP_HOOK_INSIDE`), entao o conjunto dos 8 hooks
internos permanece inalterado. Ha teste novo em
`tools/test_coop_rotating_platforms_live.py`.

### 16.2 Headless capture

`0a6ddb4` conecta a captura headless do framework ao host desktop em
`src/main.c` (saida de video/audio quando `HeadlessCapture_Enabled()`), e
`5e7eb47` fixa o capture SDK e restaura o estado nativo do host. O modo e
inerte no uso normal; nao altera o pacote de release.

### 16.3 Preflight de save-state

`src/smw_cpu_infra.c` valida o estado combinado antes de carregar (magic
`HST1`, versao do guest e tamanho do estado de execucao), evitando ler
snapshots de builds incompativeis.

### 16.4 Framework e diagnostico

O `snesrecomp` salta 122 commits (APU nativa, mouse bindings, screenshots,
rewind, overlay keys, dispatch e PPU). O mod
`super-mario-world.developer.diagnostics` passa a vir **ligado por padrao** em
perfis novos; o `state.toml` entregue no pacote forca `recording = false`, e
nenhuma gravacao e ativada sem o usuario mexer no launcher.

---

## 17. Sincronizacao com o upstream v0.15.14

* Data: 30/11/2026.
* Merge `5e61fab` do upstream **v0.15.14** (28 commits, incluindo 0.15.12 e
  0.15.13) no branch `ptbr`.
* Submodulos: `snesrecomp` `4348bdb` -> `5361c53` (+79 commits) e `recomp-ui`
  `2816a54` -> `c5ed585` (+253). O framework passou a trazer os cores
  compartilhados `recomp-mod-core`, `recomp-persistence-core`,
  `recomp-diagnostics-core` e `recomp-input-core`.
* Tag de seguranca: `pre-sync-20261130-0954`.
* Release: `v0.15.14-ptbr` (zip 7,48 MB, sem capa do launcher).
* Validacao: build completo, boot headless e `--benchmark 300` -> ~390 fps.

### 17.1 Conflitos resolvidos

* `recomp/funcs.h` (modify/delete): mantido **removido**. O arquivo e gerado
  pelo regen e continua no `.gitignore`.
* `src/main.c`: mantida a inicializacao de mods do port, que passa o SHA da ROM
  traduzida e trata a indisponibilidade como **nao fatal** (o upstream passou a
  exigir a ROM stock e abortar). O helper novo `SmwInitializeModCatalog`
  permanece no repositorio, sem uso neste port.

### 17.2 Pipeline de geracao unificado

`tools/regen.sh` virou um wrapper de `snesrecomp/tools/regen_project.sh`;
`--stock --no-tests` continua valido. A identidade da ROM agora vem de
`rom_identity.txt`, que neste fork declara a ROM traduzida:

```
rom_file = smw.sfc
expected_crc32 = 82B20638
expected_sha256 = f0bb0f40...46dfa
```

O `recomp-persistence-core` exige **ZLIB >= 1.2.9**. Como nao ha vcpkg no
ambiente, foi compilada uma zlib estatica 1.3.1 (VS 2022 x64) e o `build.ps1`
ganhou o parametro `-ZlibRoot`, que por padrao aponta para
`<projeto>\deps\zlib-install` e configura `CMAKE_PREFIX_PATH` e
`ZLIB_USE_STATIC_LIBS=ON`. O executavel nao depende de `zlib.dll`.

### 17.3 Falcon multi-dono e hooks de co-op LLE

O upstream passou a aplicar `FALCON-STEP-CRUSH` nos 4 donos emitidos de
`$00:E9FB` (`expected_matches = 4`). O `apply_overrides.py` deste fork agora:

* aceita `func_match` como tupla (`_patch_owners`/`block_owner_matches`);
* ignora o patch somente quando **todos** os donos sao exclusivos do
  interpretador (`interpreter_only_patches`);
* ajusta a contagem esperada para os donos AOT (`aot_owner_count`).

O `apply_coop_hooks.py` passou a aceitar sitios cuja linha de dispatch e
all-NULL, usando `interpreted_coverage`. Nesta ROM, **17 hooks** ficaram
LLE-covered e sao atendidos pelo mesmo observador de `coop_hooks.def` no
interpretador; o build lista os waivers. Os 8 `COOP_HOOK_INSIDE` continuam
presentes.

### 17.4 Mudancas de gameplay do upstream

Plataformas giratorias, crusher Layer 3 (`0x02D49C`), pontes de turn-block
(`0x01B852`), ancora de riders em bosses e continuacoes nativas de colisao.
Nenhum desses arquivos conflitou com os ajustes PT-BR.

---

## 18. Mudanca do projeto para `D:\OpenCode\SuperMarioWorldPTBR`

* Data: 06/12/2026.
* O projeto deixou `C:\Users\Usuario\Documents\Projeto Padrão` e agora vive em
  `D:\OpenCode\SuperMarioWorldPTBR`, que e a **raiz do repositorio**.
* O caminho e ASCII e sem espacos, entao o build **nao usa mais a junction**
  `C:\smw-ptbr`; ela foi removida. O `build.ps1` mantem a junction apenas como
  fallback para clones em caminhos com acento.
* Dados locais que nao entram no git:
  * `rom/` — ROM stock, patch IPS e ROM traduzida;
  * `saves/` — saves do usuario preservados;
  * `deps/zlib-install/` — zlib estatica usada pelo `recomp-persistence-core`;
  * `_backup/docs-repo-pre-delete.bundle` — historico do antigo repositorio de
    docs (apagado no GitHub).
* O `.gitignore` passou a cobrir `rom/`, `deps/`, `_backup/` e `saves/`.
* O `build.ps1` procura a zlib em `<projeto>\deps\zlib-install` por padrao.
* O registro do Port Keeper (`port-sync.repos.json`) aponta para o novo clone e
  para `D:\OpenCode\SuperMarioWorldPTBR\tools\build.ps1`.

---

## 19. Sincronizacao com o upstream v0.15.17 (host compartilhado)

* Data: 20/12/2026.
* Merge `ce172a6` do upstream **v0.15.17** (38 commits: 0.15.15, 0.15.16 e
  0.15.17) no branch `ptbr`.
* Submodulos: `snesrecomp` `5361c53` -> `72c9356` e `recomp-ui` `c5ed585` ->
  `5faf8cd`; novos shared cores `recomp-audio-core`, `recomp-compression-core`
  e `recomp-presentation-core`.
* Tag de seguranca: `pre-sync-20261220-0121`.
* Release: `v0.15.17-ptbr`.

### 19.1 Conflitos resolvidos

* `README.md`: mantido o bloco PT-BR no topo e o conteudo novo do upstream
  abaixo.
* `rom_identity.txt`: mantidos `expected_crc32 = 82B20638` e o SHA-256 PT-BR,
  acrescentando `game_id = super-mario-world-us` do upstream.
* `src/main.c`: adotada a versao do upstream. O arquivo passou de 3158 para
  184 linhas; o host compartilhado assumiu config, launcher, mods, ROM e
  entrada.

### 19.2 Nova arquitetura (host compartilhado)

O port agora usa `snesrecomp_desktop_main`, com o `main.c` descrevendo apenas a
identidade do jogo (`SnesDesktopHostGame`). Foram removidos do repositorio
`src/config.c/.h`, `src/foreign_controller.c/.h`, `src/mod_audio.c/.h`,
`src/opengl.c`, `third_party/gl_core` e os pacotes SDL2 NuGet.

Consequencias para o PT-BR:

* A verificacao da ROM usa `rom_identity.txt` (nosso CRC/SHA) via
  `snesrecomp_rom_identity.h`, entao a identidade PT-BR continua efetiva.
* A inicializacao de mods e do launcher e feita pelo host usando essa mesma
  identidade.
* O ajuste "teclado sempre ativo para P1 mesmo com controle" **nao existe no
  host compartilhado**: `PollLocalControls` so le o teclado quando o assento
  esta em Teclado (`player_src == 1`). Como o `snesrecomp` e submodulo do
  upstream, esse comportamento nao foi reaplicado neste fork.

### 19.3 Novo sistema de build

O pipeline antigo (`tools/regen.sh` + CMake direto) foi substituido por
`snesrecomp/tools/build_game.py` (dirigido por `title.json`) e
`package_game.py`. Consequencias:

* **MinGW GCC/G++ obrigatorio no Windows**; o MSVC e rejeitado no configure.
  Instalado o WinLibs GCC 16.2.0 (UCRT, POSIX) via winget
  (`BrechtSanders.WinLibs.POSIX.UCRT`).
* O `build_game.py` recusa `build/` e cache no drive C:.
* O `recomp-persistence-core` continua exigindo ZLIB >= 1.2.9; foi compilada
  zlib 1.3.1 com MinGW em `deps/zlib-mingw` e o `build.ps1` a injeta via
  `--define`.
* A versao do executavel vem de `VERSION`; o `build.ps1 -Version` grava o valor
  apenas durante o build e o restaura depois.
* O `tools/build.ps1` foi reescrito como wrapper do `build_game.py`.

### 19.4 Mods desligados e capa original

* Os pacotes do catalogo declaram o SHA da ROM stock, nao o da traduzida. Sem
  `state.toml`, os defaults (widescreen e diagnostico ligados) faziam o plano
  de mods ser rejeitado. A release leva um `state.toml` com **todas as features
  desligadas**.
* O novo `SnesGame.cmake` exige uma capa (`FATAL_ERROR` se faltar). Foi gerada
  uma capa **original** (`recomp/launcher/boxart.tga`), sem arte, personagens
  ou logotipos da Nintendo: fundo em gradiente, titulo nominativo e selo PT-BR.

### 19.5 Validacao

* Build completo pelo novo pipeline (regen + compilacao MinGW): exit 0.
* Execucao headless com a ROM traduzida por 300 frames (`--exit-at-frame`):
  exit 0, `SnesInit` ok e 72,2% dos ciclos do S-CPU em codigo nativo.
* O flag `--benchmark` antigo nao existe mais no host novo.
### 19.6 Empacotamento da release

O `package_game.py` oficial montou o stage (exe, assets, catalogo de mods,
licencas basicas), mas nao conseguiu fecha-lo sozinho:

* a atribuicao de licenca do runtime MinGW estatico falhou
  (`Cannot attribute static MinGW-w64 runtime: crt2.o`), pois o catalogo revisado
  nao conhece os objetos do GCC 16.2 do WinLibs;
* a auditoria do helper Falcon nao reconhece o Python 3.12.10 instalado (o
  catalogo revisado e do 3.12.5), motivo pelo qual `content_helpers` foi
  removido de `title.json`/`title-coop.json`;
* o `state.toml` nao pode ir no stage inicial (o script compara a arvore do
  catalogo com a lista declarada).

O stage oficial foi finalizado a mao: incluidos `state.toml` (mods
desligados), `keybinds.ini`, `LEIA-ME.txt` e os avisos em `licenses/`
(fontes, imgui, SDL3, libjuice, MinGW-w64). O zip foi gerado com
`Compress-Archive` e validado extraindo em pasta limpa e rodando 300 frames com
a ROM traduzida (exit 0).

* Zip: 11.179.111 bytes (10,66 MB)
* SHA-256: `fa63b22df860371e5987826e5ace05a30aaa1bcdf3c9ce432e7b6f404fc4b5e1`
* Release: `v0.15.17-ptbr`

> O exe e autocontido: liga o runtime MinGW estaticamente e depende apenas de
> DLLs do proprio Windows.
