# GHC 9.4.8

Built by the chain's [GHC 8.8.4](../ghc88/README.md) with `configure && make`:
registerised with the native code generator, GHCi, SMP, static only. It builds
[GHC 9.12.4](../ghc912/README.md). 9.4.8 asks for 9.0 or later; the floor is
lowered to 8.8, and three patches stand in for what 8.8.4 lacks. 8.10, 9.0
and 9.2 are skipped.

```sh
nix-build -A ghc94           # GHC 9.4.8
nix-build -A ghc94.happy120  # happy 1.20.1.1, compiled by 8.8.4
```

## Files

| File | What it is |
|---|---|
| `default.nix` | the scope: the compiler and happy 1.20.1.1 |
| `ghc.nix` | GHC 9.4.8 |
| `happy120.nix` | happy 1.20.1.1, which builds 9.4.8 to 9.14.1. Its parsers are regenerated from the release tag's grammars by the chain's happy 1.19.5, then taken to a fixed point |
| `*.patch` | the StgCRunAsm fix and the three patches below |

## What 8.8.4 lacks

9.4.8's floor was raised to 9.0 after the release candidates (#21633,
#22245): Hadrian builds the in-tree `bytestring` with the boot compiler, and
its `Lift` instance uses a quote where template-haskell 2.19 expects
`Quote m`, which only 9.0's quotes give. The make build system does not
build `bytestring` at stage 0, so that failure never happens here. Every
patch works around something GHC 8.10 added, not 9.0:

| patch | where | what |
|---|---|---|
| `template-haskell-no-saks.patch` | template-haskell, stage 0 | two standalone kind signatures in `Lib.Internal` become an inline kind annotation and an inferred kind |
| `parser-result-data.patch` | the stage-1 compiler | the lexer's `ParseResult` is a newtype over an unboxed sum, with `POk` and `PFailed` as pattern synonyms (`UnliftedNewtypes`); it goes back to a data type with those two constructors |
| `ghc-prim-0.5-primitives.patch` | ghc-heap at stage 0, the stage-1 compiler | `closureSize#` and the `Int32Rep`/`Word32Rep` constructors, which 8.8's ghc-prim doesn't have, go under `__GLASGOW_HASKELL__ >= 810`; nothing in a compiler running on 8.8 reaches them |

Everything else in 9.4.8's compiler still carries its `< 811` guards, so it
is still written for an 8.10 boot. 8.8 falls on the same side of them.

## How I checked it

The patches also reach stage 2, so I compared this 9.4.8 with one built from
the same patched source by a 9.0.2. The two installs have the same 1,846
files, and they differ only where the boot compiler leaves a trace:

- `GHC.Settings.Config` records the booter version: `Config.o` is the one
  object of `libHSghc` that differs, `bin/ghc` differs in the three bytes of
  `9.0.2`/`8.8.4` in `.rodata`, and the `ghc` package's ABI hash follows;
- the RTS objects are identical once their debug information is stripped:
  Nix's cc wrapper passes `-frandom-seed=<output hash>` and gcc records it
  in `DW_AT_producer`. The programs in `lib/ghc-9.4.8/bin` have the same
  `.text`, `.rodata` and `.data`, but for `ghc`'s booter version;
- the package `.conf` files and the wrappers in `bin/` name the output path;
- the other interface files differ in hashes only. Most of them record a
  different hash for their `cabal_macros.h` (`addDependentFile`). I haven't
  looked at what differs in those headers.

So 8.8.4 and 9.0.2 build the same compiler. It is not quite the release's:
`Lib.Internal` in template-haskell and the modules around the lexer in `ghc`
differ.

## Notes

- **The last GHC built with make.** 9.4 is the last release that carries the
  make build system, and it keeps it only for a boot compiler older than 9.1.
  An 8.8.4 is one. nixpkgs 23.11 and Guix both build 9.4 this way.
- **happy and alex are required** even though the tarball ships every
  generated parser and lexer. The compiler, genprimopcode and hpc declare
  `build-tool-depends: alex >= 3.2.6, happy >= 1.20.0`, and ghc-cabal refuses
  to configure them without the programs. They are happy 1.20.1.1 (here) and
  7.4.2's alex 3.2.7.4. Both also regenerate the parsers and lexers, and
  Cabal's lexer.
- **StgCRunAsm.** The make build links `rts/StgCRunAsm.S` on every
  architecture, and on x86-64 that object carries no `.note.GNU-stack`, so
  every program would be marked as needing an executable stack.
  `StgCRunAsm-only-when-needed.patch` is Guix's copy of upstream d61f7428;
  the install check asserts `StgCRunAsm.o` absent from `libHSrts.a`.
- **`--with-gmp-*`.** From 9.0, ghc-bignum records a GMP library directory
  only when configure is given one, and without it the compiler cannot link
  a program outside Nix; the install check asserts the directory.
- **Non-PIE** through the cc wrapper. **Test:** `common/test/T3.hs`.
