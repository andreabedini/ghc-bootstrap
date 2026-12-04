# GHC 6.10.4 by MicroHs

GHC 6.10.4's compiler compiled by MicroHs 0.17, with no GHC 6.2.2 or 6.6
before it. This is a probe of a shorter chain, Hugs → MicroHs → 6.10.4, not
part of the chain. The chain's [GHC 6.10.4](../ghc610/README.md) is built by
6.6.

```sh
nix-build -A ghc610mhs           # the compiler, linked and installed
nix-build -A ghc610mhs.inst      # with its runtime and libraries; runs test/Hello.hs
```

It is a stage-1 compiler, unregisterised via C, with no GHCi and no native
code generator. It runs on the MicroHs runtime.

## Steps

| attribute | file | what |
|---|---|---|
| `.mhs` | `mhs.nix` | the chain's mhs plus `mhs-patches/`, compiled by the chain's mhs |
| `.tree` | `tree.nix` | the source tree, edited, configured and its generated files made, without a GHC |
| `.hc` | `hc.nix` | the whole compiler as one C file, from a cold mhs compile (about 14 minutes) |
| (itself) | `ghc.nix` | that C linked with the MicroHs runtime and `cbits/`, and a topdir |
| `.ghcPrim` | `ghc-prim.nix` | `libraries/ghc-prim`, module by module |
| `.rts` | `rts.nix` | the runtime system and libffi, by the tree's `rts/Makefile` with this compiler as `HC` |
| `.integer`, `.base` | `library.nix` | those libraries, by `ghc -M` and one `ghc -c` per module |
| `.inst` | `inst.nix` | the compiler with a `package.conf` of all of them; compiles and runs `test/Hello.hs` |

## The runtime and the libraries

`rts.nix` copies the tree to the path its `configure` recorded and runs the
tree's own `rts/Makefile`, with this compiler for the Haskell and Cmm
files. `genapply`, which writes `AutoApply.cmm`, is compiled by mhs with
`genapply.patch` and `-DNO_REGS`, as the tree's Makefile does for an
unregisterised build: genapply takes its argument registers from
`MachRegs.h` when it is compiled, and this compiler passes every argument
on the stack. The patch is separate from `utils.patch` so that changing it
does not rebuild `.hc`.

The libraries are built without Cabal. `cabal-modules.py` reads the modules
from the `.cabal` file. `library.nix` compiles them the way 6.10.4's own
build does: `ghc -M` writes the dependencies and make runs one `ghc -c` per
module. `ghc --make` cannot build base: in one session that compiles
`GHC.Word` and the `Foreign.Storable` boot loop, 6.10.4 panics with
"tcIfaceGlobal (local): not found: GHC.Word.W#". The chain's 6.10.4 does
the same, so this is 6.10.4's, not MicroHs's.

`pkgconf.py` turns a package description in `ghc-pkg`'s input form into the
`InstalledPackageInfo` that 6.10.4 reads from `package.conf`, as there is no
`ghc-pkg` yet.

## The source tree without a GHC

- **configure** asks for a GHC. It gets a stand-in that answers the version
  questions, and a shell `pwd` for the one it would have compiled.
- **Parsers and lexers** are regenerated from their grammars
  (`common/regen-parsers.sh`) with the chain's happy 1.19.5 and alex 2.1.0,
  both compiled by mhs (`ghc66.alex210ddc` builds no GHC). happy runs with no
  flags and alex without `-g`, so their output is portable Haskell.
- **genprimopcode and hsc2hs** are compiled by mhs, with `utils.patch`. They
  make the primop tables and `Fingerprint.hs`. ghc-prim's
  `GHC/PrimopWrappers.hs`, which the tarball ships, is made again and must
  be the shipped one.

## The source edits

`tree.diff` holds every edit to the compiler, to `ghc/` and to the parts of
Cabal and hpc the compiler uses, the grammars included. They fall into these
groups:

- **The post-AMP class layout:** Functor and Applicative instances, `fail`
  moved to MonadFail.
- **Syntax mhs reads differently:** `f.g` is a record field selection to
  mhs, so it gets spaces. Pragma placement, as-patterns inside record
  patterns, and the implicit `forall m` of two rank-2 synonyms are also
  rewritten.
- **Libraries MicroHs lacks or has differently:** the FastString table is a
  `Data.Map`, there is no `ByteArray#` in Binary, and there is no `hTell` in
  StringBuffer. `catch` becomes `catchIOError`.
- **Running other programs:** SysTools runs gcc and cpp synchronously
  through `ProcessCompat.runProcessToFile`, with their output going to a
  temporary file, instead of `runInteractiveProcess` and reader threads.
  `getModificationTime` calls `stat`. Both are C in `cbits/`.
- **`Module.lhs-boot`** declares the whole `Module` record, because mhs
  cannot link a boot-file value whose definition is a record field.

`shims/` holds modules for what MicroHs's libraries lack: the
`System.Directory` functions MicroHs leaves out (`DirectoryCompat`),
`Data.Tree`, old-time's `System.Time`, and GHC internals the compiler
imports. It comes first on the search path, ahead of `common/shims` and
6.2.2's shims.

## MicroHs fixes

`mhs.nix` builds the chain's mhs again with four patches. The chain's own
mhs is left unchanged, so nothing after it is rebuilt.

- **0003, record update on a polymorphic type.** The update did nothing when
  the type's first constructor has no fields:
  `data R a = A | R { x :: a, y :: Int }`, then `(R 'c' 1) { y = 2 }`,
  keeps `y = 1`. GHC's `Pat` type starts with `WildPat`, so the compiler gave
  false overlap and non-exhaustive warnings. Open on MicroHs master.
- **0004, live empty arrays freed by the GC** (upstream 16fc60ec, after
  0.17.0.0). Compiling ghc-prim's `GHC.Tuple` crashed.
- **0005, the char and short peeks and pokes** that mhs counts as the
  runtime's but 0.17's runtime does not register. Fixed on master.
- **0006, `Int8`, `Int16` and `Int32` wrap around** instead of raising
  `Overflow`, as GHC's do. GHC's constant folding narrows literals with
  `fromInteger` (`Literal.narrow32IntLit`), and compiling base's `GHC.Int`
  panicked with "arithmetic overflow".
