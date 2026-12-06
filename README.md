# Mercusys MR80X v2 / MR3000X: CPU overclock 1008 → 1512 MHz

[ENG](#eng) · [PL](#pl)

---

<a id="eng"></a>
## [ENG]

**+50% CPU performance** (CoreMark 6 775 → 10 153) on the Mercusys MR80X v2
running OpenWrt. The CPU clock goes from the stock 1008 MHz up to 1512 MHz.
The voltage stays the same.

> **EXPERIMENTAL. Use at your own risk.** Only one router has been tested so far.
> Every chip is different, and yours may not reach 1512 MHz. The CPU voltage
> is fixed in hardware (1.1 V) and cannot be raised. The ready image (below)
> runs from RAM only and does not write anything to flash.

### Results

Tested 2026-12-06 on one MR80X v2. The SoC reports itself as **IPQ0509**
(soc_id 504), the IPQ5018 family, 2× Cortex-A53. OpenWrt main a396f385,
kernel 6.18.66.
Real clock measured with the CPU cycle counter (`perf stat`), not with what
Linux reports. CoreMark (EEMBC, 2 threads, gcc 15.3 `-O2 -mcpu=cortex-a53`).

| Clock | Real clock | CoreMark | Gain | Temperature |
|---|---|---|---|---|
| 1008 MHz (stock) | 1.008 GHz | 6 775 | – | 42 °C |
| 1104 MHz | 1.103 GHz | – | ~+9% (est.) | – |
| 1200 MHz | 1.200 GHz | – | ~+19% (est.) | 41 °C |
| 1296 MHz | 1.296 GHz | – | ~+29% (est.) | 42 °C |
| 1392 MHz | 1.392 GHz | 9 377 | **+38%** | 44 °C |
| 1512 MHz | 1.510 GHz | 10 153 | **+50%** | 43 °C |
| 1608 MHz | – | kernel crash in < 1 s | – | – |

- Performance scales exactly with the clock (3.36 CoreMark/MHz per core).
- The temperature barely changes.
- 1104–1512 MHz passed a short stress test on both cores, with checksum
  verification and no errors.
- 1512 MHz: 10 min of CoreMark (26 runs, 0 errors, 43–45 °C) and a 5 min
  `mr80x-oc test` through the kernel (0 errors, 46 °C).
- **Tested on one unit only.** 1512 MHz hung the router twice: once while
  switching clocks in the first test of the image, and once under heavy
  network load (iperf3 to the router itself). **Use 1392 MHz for a router in
  service; treat 1512 MHz as a benchmark setting.**

### Option 1: try it without building (ready image)

Download `mr80x-v2-overclock-initramfs.itb` from **Releases**. It is a
standard OpenWrt (LuCI included) plus the overclock and `perf`. It boots from
RAM over TFTP, so nothing is flashed, and a power cycle brings back your
normal firmware.

You need a 3.3 V UART adapter on the board header and a TFTP server on your
PC. In U-Boot:

```
setenv ipaddr 192.168.1.111; setenv serverip <your PC IP>
tftpboot 0x44000000 mr80x-v2-overclock-initramfs.itb; bootm 0x44000000
```

After boot, the router is at **192.168.1.1** (stock OpenWrt default). The
SSH root user has no password.
**Wi-Fi is disabled in this image.** Upstream OpenWrt disables it on this
board: 256 MB of RAM is too little for ath11k with default settings. Use the
image to test and benchmark the CPU.

### Usage (`mr80x-oc`)

```
mr80x-oc list              # available clocks, current state, real GHz, temperature
mr80x-oc set 1392          # switch both cores to 1392 MHz
mr80x-oc test 1392 600     # 10 min stress on both cores: errors, real speed, temperature
mr80x-oc ramp              # test every step upwards, stop at the first error
mr80x-oc off               # back to stock 1008 MHz
```

The router always boots at the stock 1008 MHz. The higher clocks are only
used after `mr80x-oc set`. Before any clock above 1008 MHz, `mr80x-oc`
detaches the flash (UBI and the `tp_data` volume that holds the factory MAC
address). That way an unstable CPU cannot corrupt it. Reboot to bring it back.

### Option 2: build it yourself

```
git clone https://github.com/openwrt/openwrt.git && cd openwrt
./scripts/feeds update -a && ./scripts/feeds install -a
/path/to/mr80x-v2-overclock/apply.sh .
make menuconfig     # Qualcomm Atheros 802.11ax WiSoC-s → IPQ50xx → Mercusys MR80X v2
make -j$(nproc)
```

Optional, for the real-GHz readout in `mr80x-oc`: `CONFIG_KERNEL_PERF_EVENTS=y`
and `CONFIG_PACKAGE_perf=y`.

Contents of this repository:

| Path | What it does |
|---|---|
| `patches/0999-…` | Kernel: the CPU runs from a safe 800 MHz clock (GPLL0) for the moment the main CPU clock (A53 PLL) changes |
| `patches/1001-…` | Kernel: the actual fix, see below |
| `dts/…` | Extra clock steps 1104–1512 MHz for the MR80X v2 (only used after `mr80x-oc set`) |
| `files/usr/sbin/mr80x-oc` | The helper script |
| `apply.sh` | Copies all of the above into an OpenWrt source tree (safe to run twice) |

### How it works (why it did not work before)

The CPU clock comes from a PLL. Linux changes its frequency by writing a new
multiplier and asking the PLL to "update on the fly". On this chip the PLL
accepts the new value (reading it back shows the new number) but silently
keeps running at the old frequency. Linux reports e.g. 1512 MHz everywhere,
but the CPU still runs at 1008 MHz. Upstream never noticed, because it only
uses one frequency.

The fix (patch 1001) uses the full sequence instead: switch the PLL off,
write the new multiplier, switch it back on and wait for lock. Meanwhile the
CPU temporarily runs from a safe 800 MHz clock (patch 0999). This was first
proven by hand on the running router, with direct register writes and the
cycle counter, and only then turned into the patch.

### Test status

| What | Status |
|---|---|
| PLL sequence and all clocks 1104–1512 MHz | verified on hardware (register writes + `perf` + CoreMark) |
| Patch 0999, DTS clock steps, `mr80x-oc` | built and run on hardware |
| Ready image with patch 1001 (Releases) | tested on hardware: the kernel sets 1392 and 1512 MHz, real clock confirmed with `perf` |
| Stability at 1512 MHz | 10 min CoreMark + 5 min stress, 0 errors; but 2 hangs (clock switch, heavy network load); one unit only |

### Credits

- **Tris** ([@kontrola111](https://github.com/kontrola111)): project owner, idea, all hardware tests on the router.
- **Claude** (Anthropic AI assistant, in Claude Code): root-cause analysis,
  patches, scripts, measurements and this write-up, together with Tris.
- **OpenWrt project**: the firmware. The **upstream MR80X v2 port** is by
  **Johan Alvarado** (openwrt/openwrt PR #24919).
- **Linux kernel Qualcomm clock drivers**: the IPQ53xx APSS clock notifier
  and the Stromer Plus PLL sequence, which the patches reuse for IPQ50xx.
- **kuncy7** ([openwrt-nss-edma](https://github.com/kuncy7/openwrt-nss-edma)):
  **found and fixed the same PLL problem first** (2026-12-03, on a GL-B3000):
  patches 0973 (CPU detour through GPLL0) and 0975 (PLL relock with the
  Stromer Plus sequence) in their fork. Our 0999/1001 do the same for the
  MR80X v2; we reached it on our own and noticed their 0975 only after
  publishing.
- **Gameplayer-1-8** ([openwrt_mrx80_v2](https://github.com/Gameplayer-1-8/openwrt_mrx80_v2)):
  earlier community MR80X v2 port, used as a reference.
- **EEMBC**: CoreMark.

License: GPL-2.0 (same as the Linux kernel and OpenWrt), see `LICENSE`.

---

<a id="pl"></a>
## [PL]

**+50% wydajności CPU** (CoreMark 6 775 → 10 153) w Mercusys MR80X v2 z
OpenWrt. Zegar procesora rośnie z fabrycznych 1008 MHz do 1512 MHz.
Napięcie zostaje bez zmian.

> **EKSPERYMENT. Na własne ryzyko.** Na razie sprawdzony na jednym routerze.
> Każdy chip jest inny i Twój może nie osiągnąć 1512 MHz. Napięcie CPU jest
> stałe sprzętowo (1,1 V), nie da się go podnieść. Gotowy obraz (niżej)
> działa tylko z RAM i niczego nie zapisuje we flashu.

### Wyniki

Test 2026-12-06 na jednym MR80X v2. SoC zgłasza się jako **IPQ0509**
(soc_id 504), rodzina IPQ5018, 2× Cortex-A53. OpenWrt main a396f385,
jądro 6.18.66.
Prawdziwy zegar zmierzony licznikiem cykli procesora (`perf stat`), a nie
odczytany z tego, co raportuje Linux. CoreMark (EEMBC, 2 wątki).

| Zegar | Realnie | CoreMark | Zysk | Temperatura |
|---|---|---|---|---|
| 1008 MHz (fabrycznie) | 1,008 GHz | 6 775 | – | 42 °C |
| 1104 MHz | 1,103 GHz | – | ok. +9% (szac.) | – |
| 1200 MHz | 1,200 GHz | – | ok. +19% (szac.) | 41 °C |
| 1296 MHz | 1,296 GHz | – | ok. +29% (szac.) | 42 °C |
| 1392 MHz | 1,392 GHz | 9 377 | **+38%** | 44 °C |
| 1512 MHz | 1,510 GHz | 10 153 | **+50%** | 43 °C |
| 1608 MHz | – | crash jądra w < 1 s | – | – |

- Wydajność rośnie dokładnie tak jak zegar (3,36 CoreMark/MHz na rdzeń).
- Temperatura prawie się nie zmienia.
- Stopnie 1104–1512 MHz przeszły krótki test obciążenia obu rdzeni z
  kontrolą sum, bez błędów.
- 1512 MHz: 10 min CoreMark (26 przebiegów, 0 błędów, 43–45 °C) i 5 min
  `mr80x-oc test` przez jądro (0 błędów, 46 °C).
- **Testowany tylko jeden egzemplarz.** Przy 1512 MHz router zawiesił się
  dwa razy: raz przy przełączaniu zegara w pierwszym teście obrazu, raz pod
  dużym obciążeniem sieciowym (iperf3 do samego routera). **Do routera w
  codziennej pracy używaj 1392 MHz; 1512 MHz traktuj jako ustawienie do
  benchmarków.**

### Opcja 1: wypróbuj bez kompilowania (gotowy obraz)

Pobierz `mr80x-v2-overclock-initramfs.itb` z zakładki **Releases**. To
standardowe OpenWrt (z LuCI) plus podkręcanie i `perf`. Startuje z RAM przez
TFTP, więc niczego nie flashujesz, a po wyłączeniu zasilania wraca Twój
normalny firmware.

Potrzebujesz przejściówki UART 3,3 V na złączu płyty i serwera TFTP na PC.
W U-Boot:

```
setenv ipaddr 192.168.1.111; setenv serverip <IP Twojego PC>
tftpboot 0x44000000 mr80x-v2-overclock-initramfs.itb; bootm 0x44000000
```

Po starcie router ma adres **192.168.1.1** (domyślny w OpenWrt). SSH:
root bez hasła.
**Wi-Fi jest w tym obrazie wyłączone.** Upstream OpenWrt wyłącza je na tej
płycie: 256 MB RAM to za mało dla ath11k przy domyślnych ustawieniach.
Obraz służy do testów i pomiarów CPU.

### Użycie (`mr80x-oc`)

```
mr80x-oc list              # dostępne zegary, stan, realne GHz, temperatura
mr80x-oc set 1392          # przełącz oba rdzenie na 1392 MHz
mr80x-oc test 1392 600     # 10 min obciążenia obu rdzeni: błędy, realna prędkość, temperatura
mr80x-oc ramp              # testuj kolejne stopnie w górę, stop przy pierwszym błędzie
mr80x-oc off               # z powrotem fabryczne 1008 MHz
```

Router zawsze startuje na fabrycznych 1008 MHz. Wyższe zegary działają
dopiero po `mr80x-oc set`. Przed każdym zegarem powyżej 1008 MHz `mr80x-oc`
odłącza flash (UBI i wolumen `tp_data` z fabrycznym adresem MAC), żeby
niestabilny procesor nie mógł go uszkodzić. Restart przywraca wszystko.

### Opcja 2: zbuduj sam

```
git clone https://github.com/openwrt/openwrt.git && cd openwrt
./scripts/feeds update -a && ./scripts/feeds install -a
/ścieżka/do/mr80x-v2-overclock/apply.sh .
make menuconfig     # Qualcomm Atheros 802.11ax WiSoC-s → IPQ50xx → Mercusys MR80X v2
make -j$(nproc)
```

Opcjonalnie, dla odczytu realnych GHz w `mr80x-oc`:
`CONFIG_KERNEL_PERF_EVENTS=y` i `CONFIG_PACKAGE_perf=y`.

Zawartość repozytorium:

| Ścieżka | Co robi |
|---|---|
| `patches/0999-…` | Jądro: na czas zmiany głównego zegara (PLL A53) procesor przechodzi na bezpieczne 800 MHz (GPLL0) |
| `patches/1001-…` | Jądro: właściwa poprawka, opis niżej |
| `dts/…` | Dodatkowe stopnie zegara 1104–1512 MHz dla MR80X v2 (używane dopiero po `mr80x-oc set`) |
| `files/usr/sbin/mr80x-oc` | Skrypt do obsługi |
| `apply.sh` | Kopiuje to wszystko do źródeł OpenWrt (można uruchomić dwa razy) |

### Jak to działa (dlaczego wcześniej nie działało)

Zegar procesora pochodzi z PLL. Linux zmienia jego częstotliwość, wpisując
nowy mnożnik i każąc PLL „przestroić się w locie”. W tym chipie PLL przyjmuje
nową wartość (odczyt pokazuje nową liczbę), ale po cichu dalej pracuje na
starej częstotliwości. Linux wszędzie raportuje na przykład 1512 MHz, a
procesor dalej chodzi na 1008 MHz. Upstream tego nie zauważył, bo używa
tylko jednej częstotliwości.

Poprawka (łatka 1001) robi pełną sekwencję: wyłącz PLL, wpisz mnożnik,
włącz, poczekaj na synchronizację. W tym czasie procesor przechodzi na
bezpieczne 800 MHz (łatka 0999). Najpierw udowodniliśmy to ręcznie na
działającym routerze, bezpośrednim zapisem rejestrów i licznikiem cykli, a
dopiero potem zamieniliśmy w łatkę.

### Stan testów

| Co | Stan |
|---|---|
| Sekwencja PLL i wszystkie zegary 1104–1512 MHz | sprawdzone na sprzęcie (zapis rejestrów + `perf` + CoreMark) |
| Łatka 0999, stopnie zegara w DTS, `mr80x-oc` | zbudowane i uruchomione na sprzęcie |
| Gotowy obraz z łatką 1001 (Releases) | sprawdzony na sprzęcie: jądro ustawia 1392 i 1512 MHz, realny zegar potwierdzony przez `perf` |
| Stabilność przy 1512 MHz | 10 min CoreMark + 5 min obciążenia, 0 błędów; ale 2 zawieszenia (przełączanie zegara, duży ruch sieciowy); jeden egzemplarz |

### Autorzy

- **Tris** ([@kontrola111](https://github.com/kontrola111)): właściciel projektu, pomysł, wszystkie testy na routerze.
- **Claude** (asystent AI firmy Anthropic, w Claude Code): analiza przyczyny,
  łatki, skrypty, pomiary i ten opis, razem z Trisem.
- **Projekt OpenWrt**: firmware. **Upstreamowy port MR80X v2** jest autorstwa
  **Johana Alvarado** (openwrt/openwrt PR #24919).
- **Sterowniki zegarów Qualcomm w jądrze Linux**: notifier APSS z IPQ53xx i
  sekwencja PLL Stromer Plus, które łatki wykorzystują dla IPQ50xx.
- **kuncy7** ([openwrt-nss-edma](https://github.com/kuncy7/openwrt-nss-edma)):
  **ten sam problem z PLL został tam znaleziony i naprawiony wcześniej**
  (2026-12-03, na GL-B3000): łatki 0973 (objazd CPU przez GPLL0) i 0975
  (ponowne zestrojenie PLL sekwencją Stromer Plus). Nasze 0999/1001 robią to
  samo dla MR80X v2; doszliśmy do tego sami, a łatkę 0975 zauważyliśmy
  dopiero po publikacji.
- **Gameplayer-1-8** ([openwrt_mrx80_v2](https://github.com/Gameplayer-1-8/openwrt_mrx80_v2)):
  wcześniejszy społecznościowy port MR80X v2, używany jako punkt odniesienia.
- **EEMBC**: CoreMark.

Licencja: GPL-2.0 (jak jądro Linux i OpenWrt), patrz `LICENSE`.

---

I miss you Rose.
