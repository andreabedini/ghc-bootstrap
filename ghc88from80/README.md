# GHC 8.8.4 by 8.0.2

GHC 8.8.4 built by the chain's [GHC 8.0.2](../ghc80/README.md), with no 8.4.4
before it. This is a probe of a shorter chain, not part of the chain. The
chain's [GHC 8.8.4](../ghc88/README.md) is built by 8.4.4.

```sh
nix-build -A ghc88from80           # GHC 8.8.4, configure and make with 8.0.2
nix-build -A ghc88from80.control   # the chain's 8.8.4 (8.4.4) with the same patches
```

Both 8.8.4s come from the chain's own recipe, `ghc88/ghc.nix`, called with
8.0.2 in place of 8.4.4, so the chain's hashes don't change. The compiler is
the same as the chain's: registerised with the native code generator, GHCi,
SMP, static only.

## Why 8.8.4 asks for 8.4

8.8.4's `configure` wants 8.4 or later, following GHC's rule of building with
the two previous major releases. With the floor lowered to 8.0, the build
runs into two kinds of problem. 8.8.4 uses library functions that 8.2 and 8.4
added, without the fallbacks that 8.4.4, which still builds with 8.0, had
for most of them. And it trips over two bugs in 8.0's type checker.

## What 8.0.2 lacks

| patch | where | what |
|---|---|---|
| `cabal-bootstrap-filepath.patch` | `ghc-cabal` | `ghc-cabal`'s bootstrap compiles the in-tree `filepath` 1.4.2 but takes `MIN_VERSION_filepath` from 8.0.2's 1.4.1, so Cabal defines an `isExtensionOf` that the module it imports already exports; it hides the imported one |
| `base-4.9-bounds.patch` | `template-haskell` at stage 0, the compiler | `base >= 4.11` becomes `base >= 4.9` |
| `base-4.9-compat.patch` | `ghc-boot`, `ghc-heap` and `ghci` at stage 0, the stage-1 compiler | fallbacks for base before 4.10 and 4.11 and containers before 0.5.9, most of them as 8.4.4 had them: no package database locking without `GHC.IO.Handle.Lock`, `Binary` instances for the old `Typeable` `TypeRep`, a local `plusForeignPtr`, `Semigroup` from `Data.Semigroup` in `GhcPrelude`, key lists instead of `Eq1 IntMap`, `PtrRepLifted`/`PtrRepUnlifted` for `LiftedRep`/`UnliftedRep`, and `Data.Semigroup`'s `<>` for `Either` in `RdrHsSyn` |
| `hsinstances-per-pass.patch` | the stage-1 compiler | 8.0 names the bindings a derived `Data` instance generates (`$t…`, `$c…`) after the type constructor alone, so two derived instances of one type constructor in one module clash; 8.4.4 accepts them. `HsInstances` derives 225 instances, one per pass for each type. They move into one module per pass (`HsInstancesPs`, `HsInstancesRn`, `HsInstancesPsRn`, `HsInstancesTc`), which reach each other's instances through two hs-boot files. In `HsSyn`, `HsModule`'s three instances become one with an explicit context |
| `listpat-rn-ticket-14396.patch` | the stage-1 compiler | `type instance XListPat GhcRn = Maybe (SyntaxExpr GhcRn)` names `SyntaxExpr` through `HsExpr`'s hs-boot file, and 8.0.2 panics compiling `HsExpr` (`tcIfaceGlobal (local): not found`). A note in `HsPat.hs` says this extension triggers #14396 in 8.0.2; I haven't read the ticket. The instance moves into `HsExpr`, next to `SyntaxExpr` |

The first two come from `ghc-cabal` failing: to compile, then to configure
`template-haskell`. I found the others by typechecking the stage-0 libraries
and the stage-1 compiler with 8.0.2 (`-fno-code`) in a copy of a failed
build's tree. The typecheck didn't hit the panic; the build did, compiling
`HsExpr` on its own (`ghc -c`).

## The check

The patches also change what stage 2 compiles, so the probe can't be
compared with the chain's 8.8.4 directly. `.control` is the chain's 8.8.4,
booted by 8.4.4, with the same five patches. The two installs have the same
1,592 files, and 1,467 of them are byte-identical. The others:

- the interface files: `Config.hi` records the booter version, and 13
  others differ in hashes only. So do the `ghc` package's ABI hash in its
  `.conf` file and the package cache;
- the package `.conf` files and the wrappers in `bin/` name the output path,
  and so do the C programs `hp2ps` and `unlit` in their run path;
- the object code of the libraries and the Haskell programs. Their
  interfaces, which carry the optimised Core of every unfolding, are the
  same, but the native code differs in its local labels and in the order of
  its blocks. I think the two stage-1 compilers number their uniques
  differently, because they force their thunks in a different order; I
  haven't checked that.

To see whether the two compilers behave differently, I compiled the 36
modules of 8.8.4's `containers` (0.6.2.1) with `-O2` with both installs.
The 36 object files are byte-identical, and the interface files differ only
where they record the install's path.

So 8.4.4 is not needed to build 8.8.4: with these five patches, 8.0.2 and
8.4.4 build compilers that compile the same code. The patches reach stage 2
as well, so the compiler is not quite the chain's 8.8.4: `HsInstances` is
split, and `XListPat GhcRn` is defined in `HsExpr`.
