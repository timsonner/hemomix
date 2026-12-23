# Native Windows x86_64 feasibility (Blood 0.0.19)

This note records a measured spike of `timsonner/hemomix` at `7485dfcd35c5359835ea35ae9008d67486b9d8d4` on a Windows Cloud Agent VM. The compiler under test is Blood 0.0.19 from `anomalyco/blood` tag `v0.0.19` at `2d107f137191b2c89b36998034017627a48fbf34`.

MEASURED: Result: Hemomix check, lint, test, release build, offline WAV mix, and the native mixer window all succeeded on this VM after a Windows Blood 0.0.19 compiler was available. The published Blood 0.0.19 release still has no Windows archive, and this VM cannot follow `docs/windows-bootstrap.md` as written.

## Environment

MEASURED: `Get-CimInstance Win32_OperatingSystem` reports Microsoft Windows Server 2022 Datacenter, version 10.0.20348, 64-bit, 16773164 KiB visible memory.

MEASURED: `Get-CimInstance Win32_Processor` reports INTEL(R) XEON(R) PLATINUM 8559C with 4 cores and 4 logical processors.

MEASURED: `$PSVersionTable.PSVersion` reports Windows PowerShell 5.1.20348.6016.

MEASURED: `git --version` reports git version 2.56.1.windows.1. `python --version` reports Python 3.12.10.

MEASURED: `C:\Users\Docker\hemomix-win-spike\avx2_probe.exe` printed `cpuid_avx=1 cpuid_osxsave=1 cpuid_avx2=1` and exited 0.

MEASURED: at the start of the spike, `clang`, `lld-link`, `cl`, the MSVC toolset, and the Windows SDK were absent from PATH.

MEASURED: after install, Visual Studio Build Tools 2022 17.14.47 is present. `cl` reports Microsoft (R) C/C++ Optimizing Compiler Version 19.44.35230 for x64. MSVC tools live under `VC\Tools\MSVC\14.44.35207`. Windows SDK include directory `10.0.26100.0` is present.

MEASURED: LLVM 21.1.8 was downloaded from `https://github.com/llvm/llvm-project/releases/download/llvmorg-21.1.8/clang+llvm-21.1.8-x86_64-pc-windows-msvc.tar.xz` (942572476 bytes, SHA-256 `749d22f565fcd5718dbed06512572d0e5353b502c03fe1f7f17ee8b8aca21a47`). `clang --version` reports clang version 21.1.8 targeting `x86_64-pc-windows-msvc`. `lld-link --version` reports LLD 21.1.8. `LLVM-C.dll` is 68573184 bytes.

MEASURED: `tar.exe -xf` could not extract the LLVM `.tar.xz` archive because this VM has no `xz`. Extraction used 7-Zip 26.06.

MEASURED: `winget install Microsoft.PowerShell` exited 0, but `C:\Users\Docker\AppData\Local\Microsoft\WindowsApps\pwsh.exe` is a 0-byte stub and `C:\Program Files\PowerShell\7\pwsh.exe` is absent. The spike used Windows PowerShell 5.1.

MEASURED: the first Visual Studio Build Tools winget install exited `-1978335230` while the Windows SDK installer held the lock. A later `winget install Microsoft.VisualStudio.2022.BuildTools` completed and `vswhere` reports installationVersion `17.14.38010.16`.

MEASURED: `wsl --status` exited 50 and printed the `wsl.exe` usage text. `wsl -l -v` exited 1. This VM has no usable WSL distribution.

UNVERIFIED: GitHub-hosted `windows-latest` has the same toolchain layout as this Windows Server 2022 Cloud Agent VM.

## Blood 0.0.19 Windows availability

MEASURED: GitHub release `v0.0.19` assets are `blood-0.0.19-linux-x86_64.tar.gz`, `blood-0.0.19-linux-arm64.tar.gz`, `blood-0.0.19-macos-arm64.tar.gz`, `SHA256SUMS.txt`, `UPGRADE.md`, `api-diff.txt`, and `api-sigs.tar.gz`. There is no `blood-0.0.19-windows-x86_64.zip`.

MEASURED: the `v0.0.19` release notes say Windows x86_64 is experimental in 0.x and is not included in this release.

MEASURED: downloaded `blood-0.0.19-linux-x86_64.tar.gz` is 125343511 bytes. SHA-256 is `1ed9c1a22f26a5de04901a0cd2ac4e5dc86fc74dc1151231d30cc01f88a1b9c8`, matching the published digest.

MEASURED: the extracted Linux compiler file starts with ELF magic `7F 45 4C 46`. `Start-Process` of that file failed with `This command cannot be run due to the error: %1 is not a valid Win32 application.` `cmd /c` reported that the file is not recognized as an internal or external command.

MEASURED: `anomalyco/blood` `docs/windows-bootstrap.md` at tag `v0.0.19` requires a first compiler from macOS, Linux, or WSL2 (`blood build blood.drive.main --emit ir --target x86_64-pc-windows-msvc`), then `ir-win\bootstrap.ps1` on Windows. This VM cannot run that Linux emit step.

MEASURED: `anomalyco/blood` `.github/workflows/windows.yml` at tag `v0.0.19` sets `BLOOD_VERSION: "0.0.18"` while `compiler/ir/version.blood` declares 0.0.19.

MEASURED: Windows Native CI run `51185889642` on tag `v0.0.19` (`2d107f137191b2c89b36998034017627a48fbf34`) failed. Job `158092177890` printed `windows.yml BLOOD_VERSION '0.0.18' drifted from compiler/ir/version.blood '0.0.19'` and exited 1. URL: https://github.com/anomalyco/blood/actions/runs/51185889642

MEASURED: Windows Native CI run `51186235186` on later `dev` commit `e586e2d8076a789720155edb95ad0f23c80dc050` succeeded, including cold bootstrap on `windows-2025`. URL: https://github.com/anomalyco/blood/actions/runs/51186235186

MEASURED: the Windows archive from that successful run, `blood-0.0.19-windows-x86_64.zip`, is 111529353 bytes. SHA-256 is `b6022a970cda352964d2e5ed3fab38d76bedc9f6f4f362b1916b576d133a1e2c`, matching the artifact `SHA256SUMS.txt`. The extracted seed `blood.exe --version` printed `blood 0.0.19 (#dee9d7ba, store vintage #c0ae8ad1)`. Seed `blood.exe` SHA-256 is `921ba88261b66a5f51f1c39f59bcd07efa4c3698867149ec9175453f357cfdce`.

That seed is a Blood 0.0.19 Windows compiler built from a later `dev` commit, not from tag `v0.0.19`. It was used only to rebuild the tagged sources.

## Blood 0.0.19 rebuild from tagged sources

Checkout: `C:\Users\Docker\blood-0.0.19` at `2d107f137191b2c89b36998034017627a48fbf34` (`v0.0.19`), with `core.autocrlf=false`.

Commands, run in a Visual Studio amd64 developer shell with LLVM 21.1.8 on PATH:

```
seed load .
seed build blood.drive.main -o blood.exe
blood.exe build --std-store std-store
```

MEASURED: seed `load .` exited 0 in 384.615 seconds.

MEASURED: seed `build blood.drive.main` exited 0 in 374.884 seconds.

MEASURED: rebuilt `blood.exe --version` printed `blood 0.0.19 (#287e189c, store vintage #c0ae8ad1)`. SHA-256 is `ef32376e220c8f38094bd4fe25506dfd7c342689c3ce3b2248e416258a21d06a`.

MEASURED: rebuilt `blood.exe build --std-store` exited 0 in 14.167 seconds. The packed store contains 28 files.

MEASURED: `Get-ChildItem std -Recurse -Filter *.blood` in the tagged checkout counted 600 files.

MEASURED: The tagged Blood sources rebuilt on this VM with no compiler crash and no linker error.

## Hemomix commands

Working directory: `C:\agent\repos\hemomix` at `7485dfcd35c5359835ea35ae9008d67486b9d8d4`.

Compiler: rebuilt Blood 0.0.19 (`#287e189c`) with `BLOOD_STD_STORE` pointing at the rebuilt store, LLVM 21.1.8, and `BLOOD_WIN_DIRECT_LLD=1`.

First cold run after the compiler rebuild:

MEASURED: `blood check` exited 0 in 8.101 seconds and printed `ok: check`.

MEASURED: `blood lint` exited 0 in 2.019 seconds. Output contained 84 advice lines and 0 warn or error lines.

MEASURED: `blood test` exited 0 in 12.198 seconds and printed `ok listed=0 picked=48 executed=48 passed=48 failed=0 skipped=0 refused=0`.

MEASURED: `blood build hemomix.main --release -o hemomix.exe` exited 0 in 20.610 seconds and printed `ok: built hemomix.main -> hemomix.exe`.

Warm rerun on the same tree after this report was drafted:

MEASURED: `blood check` exited 0 in 0.076 seconds and printed `ok: check`.

MEASURED: `blood lint` exited 0 in 0.072 seconds with 84 advice lines and 0 warn or error lines.

MEASURED: `blood test` exited 0 in 5.624 seconds with 48 passed and 0 failed.

MEASURED: `blood build hemomix.main --release -o hemomix.exe` exited 0 in 2.730 seconds.

MEASURED: `hemomix.exe` is 2364416 bytes. SHA-256 is `60c2643356d6dda2edcd3cee3c9f44040931df337a59ad722342771dd5870e38`. `dumpbin /headers` reports `8664 machine (x64)` and `20B magic # (PE32+)`.

MEASURED: `dumpbin /dependents hemomix.exe` lists `d3d12.dll`, `dxgi.dll`, `DWrite.dll`, `dcomp.dll`, `dwmapi.dll`, `IMM32.dll`, `ole32.dll`, `OLEAUT32.dll`, `USER32.dll`, `KERNEL32.dll`, UCRT api-ms-win-crt DLLs, and `VCRUNTIME140.dll`.

MEASURED: `vendor/ui/win` compiled and linked. No Hemomix source under `vendor/` was changed.

## Offline WAV mix smoke test

Fixture: 48000 Hz stereo PCM16, 0.1 seconds, 440 Hz, amplitude 0.2, written by a short Python `wave` script.

MEASURED: `hemomix.exe mix --out mix.wav tone.wav` exited 0 in 0.061 seconds. Telemetry printed `strip voice peak_dbfs=-13.980195340071585 rms_dbfs=-17.202679908502784`, `strip desktop peak_dbfs=-inf rms_dbfs=-inf`, and `master peak_dbfs=-13.980195340071585 rms_dbfs=-17.202679908502784`.

MEASURED: the output file is 40364 bytes, RIFF/WAVE, format 3, 2 channels, 48000 Hz, 32-bit, 5040 frames. The first eight float samples are 0.0 because of limiter lookahead. A Python checker printed `valid wav` and exited 0.

MEASURED: `hemomix.exe nodes` exited 0 and printed `hemomix.mix-mic` plus `hemomix.out`.

## Mixer window

MEASURED: `hemomix.exe ui` opened a responding window titled `Hemomix`. A desktop capture of that window is `docs/screenshots/hemomix-windows.png`. The capture shows the Broadcast scene, 48000 Hz, Demo tones, Mic/Music/Browser/Discord strips, and the Mix Mic master bus.

UNVERIFIED: live audio device I/O on Windows. Slice 2 meters a built-in demo tone bed. PipeWire publish is Slice 3 and is Linux-specific.

UNVERIFIED: `hemomix ui --headless-render`. That flag is documented for the Blood Linux host.

## Future windows-latest release job

A GitHub Actions job that publishes `hemomix-<ver>-windows-x86_64.zip` needs a Windows Blood 0.0.19 compiler first. Until `anomalyco/blood` publishes `blood-0.0.19-windows-x86_64.zip`, a `windows-latest` job cannot start from the official Blood 0.0.19 release assets.

When a Windows Blood archive exists, the job steps measured on this VM are:

1. Check out Hemomix with LF endings.
2. Install LLVM 21.1.8 (`clang`, `lld-link`, `LLVM-C.dll`) and Visual Studio Build Tools with the MSVC x64 toolset and a Windows 10 or 11 SDK.
3. Install the Windows Blood 0.0.19 archive and put `blood.exe` on PATH. Set `BLOOD_STD_STORE` only if the archive layout requires it.
4. Run `blood check`, `blood lint`, `blood test`, and `blood build hemomix.main --release -o hemomix.exe`.
5. Run an offline `hemomix.exe mix` smoke test on a stereo WAV fixture and check that the output is a valid WAV.
6. Pack `hemomix.exe` as `hemomix-<ver>-windows-x86_64.zip`.

UNVERIFIED: those steps on GitHub-hosted `windows-latest`. This spike ran on Windows Server 2022 in a Cloud Agent VM.

This repository does not add that workflow in this change. The missing Blood 0.0.19 Windows release archive is an upstream packaging gap, not a Hemomix compile failure.

## Upstream Blood notes

These items belong to `anomalyco/blood`, not to Hemomix:

1. Tag `v0.0.19` publishes no Windows archive. The release notes say Windows is omitted until a verified `windows.yml` artifact is passed with `include_windows=true`.
2. Tag `v0.0.19` `windows.yml` still pins `BLOOD_VERSION` to `0.0.18`, so a dispatch of that workflow on the release tag fails the version gate.
3. `docs/windows-bootstrap.md` still says releases up to `v0.0.18` have no Windows archive. `v0.0.19` also has none.
4. A Windows-only machine without WSL cannot follow the documented bootstrap, because the first compiler IR must be emitted on Linux, macOS, or WSL2.

MEASURED: No Hemomix compiler bug was found. No `vendor/` workaround was applied.
