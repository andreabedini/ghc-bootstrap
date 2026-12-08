# GHC 9.12.4 by 9.4.8

GHC 9.12.4 built by the chain's [GHC 9.4.8](../ghc94/README.md) with Hadrian,
with no 9.8.4 before it. This is a probe of a shorter chain, not part of the
chain. The chain's [GHC 9.12.4](../ghc912/README.md) is built by 9.8.4.

```sh
nix-build -A ghc912from94           # GHC 9.12.4, Hadrian with 9.4.8
nix-build -A ghc912from94.control   # the chain's 9.12.4 (9.8.4) with the same patches
```

Both 9.12.4s come from the recipe the chain's Hadrian-built GHCs share,
`common/hadrian-ghc.nix`, so the chain's hashes don't change. The compiler is
the same as the chain's: registerised with the native code generator, GHCi,
SMP, static only.

## Why 9.12.4 asks for 9.6

9.12.4's `configure` wants 9.6 or later. With the floor lowered to 9.4, two
things are missing besides the patches below.

9.12.4's `hadrian/bootstrap/` has build plans for boot compilers from 9.6.1 to
9.12.2, none for 9.4. `plan-bootstrap-9_4_8.json` is the plan cabal-install makes
for Hadrian with the chain's 9.4.8, at the index state 9.12.4's
`hadrian/cabal.project` pins, which `plan-from-cabal.py` turns into the
format `bootstrap.py` reads:

```sh
cd hadrian && cabal build --dry-run hadrian --flags=-selftest \
  -w <9.4.8>/bin/ghc --with-ghc-pkg <9.4.8>/bin/ghc-pkg
python3 ../../ghc912from94/plan-from-cabal.py dist-newstyle/cache/plan.json
```

And the compiler and two stage-0 libraries use what base 4.18 (9.6) added.

## What 9.4.8 lacks

| patch | where | what |
|---|---|---|
| `th-liftA2-base-4.17.patch` | `ghc-boot-th-next`, stage 0 | stage 0 compiles `ghc-internal`'s Template Haskell modules into `ghc-boot-th-next`; `GHC.Internal.TH.Syntax` uses `liftA2` without importing it, which the Prelude exports from base 4.18 |
| `parser-foldable1-base-4.17.patch` | the stage-1 compiler | `GHC.Parser.String` takes `minimum` from `Data.Foldable1`, which is base 4.18; on the `NonEmpty` it is used on, `Data.Foldable`'s `minimum` is the same function |

Hadrian builds with 9.4.8 from that plan, and stage 0 builds once the first
patch is in. I found the second one by typechecking the stage-1 compiler with
9.4.8 (`-fno-code`) in a failed build's tree: it is the only module of the
849 that 9.4.8 rejects.

## The check

The patches also change what stage 2 compiles, so the probe can't be
compared with the chain's 9.12.4 directly. `.control` is the chain's 9.12.4,
booted by 9.8.4, with the same two patches. The two installs have the same
2,589 files, and 2,054 of them are byte-identical. They differ only where
the boot compiler or the output path leaves a trace:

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
  and so does every program's run path. That path is a byte longer in the
  probe, so the dynamic-linking sections after it start 8 bytes later.

To see whether the two compilers behave differently, I compiled the 37
modules of 9.12.4's `containers` with `-O2` with both installs. The 37
object files are byte-identical, and the interface files differ only where
they record the install's path.

So 9.8.4 is not needed to build 9.12.4: with a bootstrap plan of its own
and these two patches, 9.4.8 and 9.8.4 build the same compiler.

It is nearly the chain's 9.12.4 too. Both patches sit behind
`MIN_VERSION_base(4,18,0)`, which holds at stage 2, and `libHSghc` has the
same objects as the chain's but for `Config.o`. Two traces of the patches
remain. The first moves `GHC.Internal.TH.Syntax` down three lines, and
`ghc-internal` records source positions from that module. The second makes
`GHC.Parser.String` use CPP, which its interface records.
