# GHC 9.4.8 by 8.8.4

GHC 9.4.8 built by the chain's [GHC 8.8.4](../ghc88/README.md), with no 9.0.2
before it. This is a probe of a shorter chain, not part of the chain. The
chain's [GHC 9.4.8](../ghc94/README.md) is built by 9.0.2.

```sh
nix-build -A ghc94from88           # GHC 9.4.8, configure and make with 8.8.4
nix-build -A ghc94from88.happy120  # happy 1.20.1.1, compiled by 8.8.4
nix-build -A ghc94from88.control   # the chain's 9.4.8 (9.0.2) with the same patches
```

Both 9.4.8s come from the chain's own recipes, `ghc94/ghc.nix` and
`ghc94/happy120.nix`, called with 8.8.4 in place of 9.0.2, so the chain's
hashes don't change. The compiler is the same as the chain's: registerised
with the native code generator, GHCi, SMP, static only.

## Why 9.4.8 asks for 9.0

9.4.8's `configure` wants 9.0 or later. The floor was raised after the
release candidates (#21633, #22245): Hadrian builds the in-tree `bytestring`
with the boot compiler, and its `Lift` instance uses a quote where
template-haskell 2.19 expects `Quote m`, which only 9.0's quotes give. The
make build system, which 9.4 keeps for a boot compiler older than 9.1, does
not build `bytestring` at stage 0, so that failure never happens here.

## What 8.8.4 lacks

With the floor lowered to 8.8, three patches are enough. Every one of them
works around something GHC 8.10 added, not 9.0:

| patch | where | what |
|---|---|---|
| `template-haskell-no-saks.patch` | template-haskell, stage 0 | two standalone kind signatures in `Lib.Internal` become an inline kind annotation and an inferred kind |
| `parser-result-data.patch` | the stage-1 compiler | the lexer's `ParseResult` is a newtype over an unboxed sum, with `POk` and `PFailed` as pattern synonyms (`UnliftedNewtypes`); it goes back to a data type with those two constructors |
| `ghc-prim-0.5-primitives.patch` | ghc-heap at stage 0, the stage-1 compiler | `closureSize#` and the `Int32Rep`/`Word32Rep` constructors, which 8.8's ghc-prim doesn't have, go under `__GLASGOW_HASKELL__ >= 810`; nothing in a compiler running on 8.8 reaches them |

Everything else in 9.4.8's compiler still carries its `< 811` guards, so it
is still written for an 8.10 boot. 8.8 falls on the same side of them.

## The check

The patches also change what stage 2 compiles, so the probe can't be
compared with the chain's 9.4.8 directly. `.control` is the chain's 9.4.8,
booted by 9.0.2, with the same three patches. Its install and the probe's
have the same 1,846 files, and they differ only where the boot compiler
leaves a trace:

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

So 9.0.2 is not needed to build 9.4.8: with these three patches, 8.8.4 and
9.0.2 build the same compiler. The patches reach stage 2 as well, so that
compiler is not quite the chain's 9.4.8: `Lib.Internal` in template-haskell
and the modules around the lexer in `ghc` differ.
