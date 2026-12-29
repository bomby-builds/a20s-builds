# ColorOS A20s audio kernel fix (prepared 2026-12-29, NOT run)

## Diagnosis (verified)
- Stock audio_*.ko + mpq-*.ko: module_layout CRC 0x08db6d32.
- TestKernel a20s-modern-backports: 0x00a13bb8. Cause: CONFIG_BPF_EVENTS
  backport adds num_bpf_raw_events/bpf_raw_events to struct module
  (include/linux/module.h:444), changing module_layout CRC. With
  MODVERSIONS, module_layout CRC reflects struct module layout and a
  mismatch rejects before module_init (no force-load; v0.5 hang).
- Pronto is rebuilt against TestKernel, so it matches the *new* CRC;
  any kernel CRC change requires rebuilding pronto too (workflow does).

## Route A (chosen): Alex's existing branch, finish it
ShortRifter/TestKernel branch `a20s-audio-abi-test` @815d89f already has:
- CONFIG_A20S_AUDIO_ABI_COMPAT (kernel/trace/Kconfig:510) ->
  BPF_EVENTS depends on !A20S_AUDIO_ABI_COMPAT. Core BPF/cgroup/netd stay.
- build_kernel.sh AUDIO_ABI_COMPAT=1 handling + config gates.
- .github/workflows/a20s-kernel.yml sets AUDIO_ABI_COMPAT=1 on that
  branch, rebuilds pronto, audits audio CRCs vs Module.symvers
  (scripts/a20s/check-vendor-audio-abi.py), packages signed boot.img.
- Last run #18 (52351988508, 2026-12-28) FAILED in 8m45s, no artifacts.
  Compile-length run => failure is at/after build, most likely the ABI
  audit (other backport CRC deltas beyond module_layout) or pronto/
  verify step. Log needed from Alex/GitHub UI to confirm exact step.

## Prepared here
1. `check-vendor-audio-abi.py.patch` - audit mpq-*.ko too (currently
   audio_* only; mpq shares stock CRC and would still be rejected),
   and --report-only mode so a failing audit still uploads artifacts
   + full mismatch list instead of dying with no output.
2. `.github/workflows/coloros-audio-kernel.yml` - bomby-builds-ready
   workflow: clone TestKernel a20s-audio-abi-test, build
   AUDIO_ABI_COMPAT=1, rebuild pronto, audit audio+mpq (report-only
   first run), package boot.img + pronto + Module.symvers + audit
   report as artifact. Sengi or ubuntu runner input. NOT dispatched.
3. Success criteria before flashing: module_layout CRC in
   Module.symvers == 0x08db6d32, audit mismatches == 0 for audio+mpq,
   pronto rebuilt CRC == same, boot.img 67108864B signed.
   Then: flash boot + ColorOS v0.10 vendor (stock unpatched audio
   modules) ; lsmod should show audio_*; revert = previous boot.img.

## Route B (fallback): rebuild techpack audio
External msm8953 4.9 techpack exists in Xiaomi/FP trees, but Samsung
AW87329 amp + sdm450 machine driver may not be in public techpack;
27 modules, source hunt. Only if Route A audit shows unfixable
non-module_layout CRC deltas.
## Route C rejected: MODVERSIONS=n / FORCE_LOAD / blanking __versions
Same ABI risk that hung v0.5. Diagnostic only, never ship.
