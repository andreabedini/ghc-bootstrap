# GHC 9.12.4

Built by the chain's [GHC 9.4.8](../ghc94/README.md) with Hadrian
(`common/hadrian-ghc.nix`). It builds [GHC 9.14.1](../ghc914/README.md).
9.12.4 asks for 9.6 or later; the floor is lowered to 9.4, with a bootstrap
plan for Hadrian and two patches for what 9.4.8 lacks. 9.6, 9.8 and 9.10 are
skipped.

```sh
nix-build -A ghc912
```

## Files

| File | What it is |
|---|---|
| `default.nix` | the derivation, through `common/hadrian-ghc.nix` |
| `plan-bootstrap-9_4_8.json` | Hadrian's bootstrap plan for a 9.4.8 boot compiler, made by cabal-install and `plan-from-cabal.py` |
| `plan-from-cabal.py` | turns cabal-install's `plan.json` into a bootstrap plan |
| `*.patch` | the two patches below |

## What 9.4.8 lacks

**A bootstrap plan.** 9.12.4's `hadrian/bootstrap/` has plans for boot
compilers from 9.6.1 to 9.12.2, none for 9.4. `plan-bootstrap-9_4_8.json`
is the plan cabal-install makes for Hadrian with the chain's 9.4.8, at the
index state 9.12.4's `hadrian/cabal.project` pins, which
`plan-from-cabal.py` turns into the format `bootstrap.py` reads:

```sh
cd hadrian && cabal build --dry-run hadrian --flags=-selftest \
  -w <9.4.8>/bin/ghc --with-ghc-pkg <9.4.8>/bin/ghc-pkg
python3 ../../ghc912/plan-from-cabal.py dist-newstyle/cache/plan.json \
  > plan-bootstrap-9_4_8.json
```

**Two imports from base 4.18 (9.6):**

| patch | where | what |
|---|---|---|
| `th-liftA2-base-4.17.patch` | `ghc-boot-th-next`, stage 0 | stage 0 compiles `ghc-internal`'s Template Haskell modules into `ghc-boot-th-next`; `GHC.Internal.TH.Syntax` uses `liftA2` without importing it, which the Prelude exports from base 4.18 |
| `parser-foldable1-base-4.17.patch` | the stage-1 compiler | `GHC.Parser.String` takes `minimum` from `Data.Foldable1`, which is base 4.18; on the `NonEmpty` it is used on, `Data.Foldable`'s `minimum` is the same function |

Hadrian builds with 9.4.8 from that plan, and stage 0 builds once the first
patch is in. I found the second one by typechecking the stage-1 compiler with
9.4.8 (`-fno-code`) in a failed build's tree: it is the only module of the
849 that 9.4.8 rejects.

Both patches sit behind `MIN_VERSION_base(4,18,0)`, which holds at stage 2,
so this 9.12.4 is nearly the release's: `libHSghc` has the same objects as
that of a 9.12.4 built from the unpatched source by a 9.8.4, but for
`Config.o`. Two traces of the patches remain. The first moves
`GHC.Internal.TH.Syntax` down three lines, and `ghc-internal` records source
positions from that module. The second makes `GHC.Parser.String` use CPP,
which its interface records.

## How I checked it

I compared this 9.12.4 with one built from the same patched source by a
9.8.4. The two installs have the same 2,589 files, and 2,054 of them are
byte-identical. They differ only where the boot compiler or the output path
leaves a trace:

- `GHC.Settings.Config` records the booter version: `Config.o` is the one
  object of the 794 in `libHSghc` that differs, `Config.hi` is the one
  interface that differs in more than its hashes, and the `ghc` package's
  ABI hash follows. `haddock` differs in the two bytes of `9.4.8`/`9.8.4`;
- the `ghc` program has the same 316,654 code symbols, of the same sizes,
  laid out in a different order (the code of `process`, for one, is
  elsewhere). The libraries it links are the same, so I think Hadrian
  passes them to the linker in a different order: the two Hadrians are
  built by different compilers from different plans. I haven't checked that;
- the debug ways of the RTS are identical once their debug information is
  stripped: Nix's cc wrapper passes `-frandom-seed=<output hash>` and gcc
  records it;
- the other 509 interface files that differ do so in hashes only;
- the package `.conf` files and the wrappers in `bin/` name the output path,
  and so does every program's run path.

To see whether the two compilers behave differently, I compiled the 37
modules of 9.12.4's `containers` with `-O2` with both installs. The 37
object files are byte-identical, and the interface files differ only where
they record the install's path.

## Notes

- **Why 9.12.4 is in the chain.** 9.14.1's configure accepts a 9.6, but its
  stage-0 GHCi needs the boot compiler's ghc-internal, which exists from
  9.10 on. So 9.12.4 sits between 9.4.8 and 9.14.1.
- Of the patches nixpkgs applies to 9.12.4, none is for x86-64 Linux with
  glibc.
- **`LANG=C.UTF-8`.** 9.12.4's `Parser.y` has non-ASCII text, and happy 1.20
  reads its input in the locale's encoding, which is ASCII in the build
  sandbox.
