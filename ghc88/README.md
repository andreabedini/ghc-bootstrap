# GHC 8.8.4

Built by the chain's [GHC 8.0.2](../ghc80/README.md) with `configure && make`:
registerised with the native code generator, GHCi, SMP, static only. It builds
[GHC 9.4.8](../ghc94/README.md). 8.8.4 asks for 8.4 or later, following GHC's
rule of building with the two previous major releases; the floor is lowered
to 8.0, and five patches stand in for what 8.0.2 lacks. 8.4 and 8.6 are
skipped.

```sh
nix-build -A ghc88
```

`default.nix` is the derivation; the rest are the patches.

## What 8.0.2 lacks

8.8.4 uses library functions that 8.2 and 8.4 added, without the fallbacks
that 8.4.4, which still builds with 8.0, had for most of them. And it trips
over two bugs in 8.0's type checker.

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

## How I checked it

The patches also reach stage 2, so I compared this 8.8.4 with one built from
the same patched source by an 8.4.4. The two installs have the same 1,592
files, and 1,467 of them are byte-identical. The others:

- the interface files: `Config.hi` records the booter version, and 13
  others differ in hashes only. So do the `ghc` package's ABI hash in its
  `.conf` file and the package cache;
- the package `.conf` files and the wrappers in `bin/` name the output path,
  and so do the C programs `hp2ps` and `unlit` in their run path;
- the object code of the libraries and the Haskell programs. Their
  interfaces, which carry the optimised Core of every unfolding, are the
  same, but the native code differs in its local labels and in the order of
  its blocks. I think the two stage-1 compilers number their uniques
  differently; I haven't checked that.

To see whether the two compilers behave differently, I compiled the 36
modules of 8.8.4's `containers` (0.6.2.1) with `-O2` with both installs. The
36 object files are byte-identical, and the interface files differ only
where they record the install's path. So 8.0.2 and 8.4.4 build compilers
that compile the same code.

This 8.8.4 is not quite the release's: `HsInstances` is split, and
`XListPat GhcRn` is defined in `HsExpr`.

## Notes

- **GHCi and SMP from here on.** This is the standard configuration (nixpkgs,
  Guix), and two upstream facts force it:
  - 8.8.4 does not compile without GHCi: `DynFlags.hs` imports `Ptr` only
    under `#if defined(GHCI)`, but stage 2 needs it either way.
  - An SMP-less threaded RTS rejects `-N` and `-qg`, and 9.12's Hadrian is
    linked with `-with-rtsopts=-I0 -qg`.

  The 6.x to 8.0 builds keep both off, because they only ever compile the next
  GHC.
- **Parsers and lexers** of 8.8.4 itself are regenerated with 7.4.2's happy
  1.19.5 and alex 3.2.7.4, and so is Cabal's lexer.
- **`GHC=`** is passed to configure. **Non-PIE** through the cc wrapper.
  **Test:** `common/test/T3.hs`.
