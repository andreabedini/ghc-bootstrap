# The chain, drawn

Six views of the bootstrap chain, as Mermaid diagrams (GitHub renders them;
elsewhere, paste into any Mermaid viewer). Each is drawn from a file in this
repository, named above it. [README.md](README.md) has the
prose; [DECISIONS.md](DECISIONS.md) has the reasons.

## 1. The whole chain, one link per compiler

From [README.md](README.md) and `default.nix`.

```mermaid
flowchart LR
    host["Host: C toolchain<br/>gcc, binutils, glibc, GMP<br/>sh, make, tar, perl, python3"]
    hugs["Hugs 98 (Sep 2006)<br/>patches 0002, 0003"]
    mhs["MicroHs (mhs)<br/>gen 1 interpreted by Hugs<br/>gen 2 == gen 3"]
    tools["cpphs, happy 1.19.5, hsc2hs<br/>compiled by mhs"]
    s1["GHC 6.2.2 stage 1<br/>compiler proper, run on<br/>the MicroHs runtime"]
    libs["rts, base, haskell98<br/>compiled by stage 1 + gcc"]
    s2["GHC 6.2.2 stage 2<br/>native"]
    s3["stage 3"]
    s4["stage 4"]
    s5["stage 5<br/>.hc only"]
    g66["GHC 6.6<br/>configure + make<br/>happy 1.16, alex 2.1.0"]
    g610["GHC 6.10.4 ... 9.14.1<br/>see section 6"]
    host --> hugs --> mhs --> tools --> s1 --> libs --> s2 --> s3 --> s4 --> s5
    s5 -. "220/220 .hc byte-identical" .-> s4
    s3 -->|"wrapped as boot;<br/>6.2.2's own make = ghc622"| g66 --> g610
```

## 2. Phase 0: the seed, Hugs to a self-hosting mhs

From `mhs/default.nix` and `mhs/bootstrap-seed.sh`. The Nix build deletes
MicroHs's shipped `generated/*.c` before anything runs and checks that the
Hugs-derived compiler reproduces the shipped `mhs.c` ([D1](DECISIONS.md#d1--the-seed-is-a-c-compiler-and-hugss-source-not-microhss-shipped-c)). The `build/`
scripts use the same release's shipped `mhs.c`, and `mhs/bootstrap-seed.sh` checks
that the compiler built from it and the Hugs-derived one write the same C.

```mermaid
flowchart TB
    htar["hugs98-plus-Sep2006.tar.gz"] -->|"patches 0002, 0003<br/>gcc -std=gnu89 -fpermissive"| hugs["runhugs"]
    msrc["MicroHs source<br/>shipped generated/*.c deleted"] --> hugs
    hugs -->|"interprets MicroHs.Main,<br/>which compiles itself"| gen1["generated/hmhs.c<br/>generation 1"]
    gen1 -->|"gcc + src/runtime"| hmhs["bin/hmhs"]
    hmhs -->|"compiles MicroHs.Main"| gen2["generated/mhs.c<br/>generation 2"]
    gen2 -->|"gcc + src/runtime"| mhs["bin/mhs<br/>installed"]
    mhs -->|"compiles MicroHs.Main"| gen3["gen3.c<br/>generation 3"]
    gen3 -. "cmp: must be identical" .- gen2
    seed["MicroHs's shipped generated/mhs.c<br/>deleted by Nix, used by build/"] -. "same C out of MicroHs<br/>(D1; bootstrap-seed.sh for build/)" .- gen2
```

## 3. The mhs-built tools, each closed by a fixed point

From `cpphs/default.nix`, `happy/happy.nix`, `happy/ddc115.nix`,
`ghc66/alex210ddc.nix` and `ghc66/alexchain.nix`. happy's seed is also
checked by diverse double compilation from happy 1.15's (D56). alex's
`Scan.hs` is checked the same way, from a scanner written by hand (D57); the alexes the GHCs are
built with come later, from their tarballs' `Scan.hs`, and agree with these
on every GHC lexer (`ghc66/alexchain-lexers.nix`).

```mermaid
flowchart LR
    subgraph cpphs["cpphs 1.20.9"]
        c0["gcc -E -traditional<br/>on polyparse only"] --> c1["round 1 cpphs<br/>no CPP at all"] --> c2["round 2<br/>installed"] --> c3["round 3"]
        c3 -. "C identical" .- c2
    end
    subgraph happy["happy 1.19.5"]
        hseed["happy-seed/<br/>Parser.hs, AttrGrammarParser.hs<br/>generation 2"] --> hb["happy built by mhs"] -->|"regenerates from .ly"| hregen["Parser.hs again"]
        hregen -. "cmp: byte for byte" .- hseed
        h115["happy 1.15's Parser.hs<br/>written by happy 1.14"] --> hddc["happy 1.15, then 1.19.5<br/>from its output, by mhs"] -->|"regenerates from .ly"| hddcout["Parser.hs again"]
        hddcout -. "diverse double compilation:<br/>byte for byte (D56)" .- hseed
    end
    subgraph alex["alex 2.1.0 and 3.2.7.4"]
        ahand["Scan.hs for alex 2.1.0<br/>written by hand"] --> aA["alex 2.1.0<br/>by mhs"] -->|"from Scan.x"| agen["Scan.hs"]
        agen -. "the tarball's, modulo<br/>blank lines and LINE pragmas" .- atar["alex 2.1.0's<br/>shipped Scan.hs"]
        agen --> aB["alex 2.1.0 again<br/>regenerates it byte for byte"] -->|"from 3.2.7.4's Scan.x"| a3["alex 3.2.7.4<br/>by mhs"] -->|"from Scan.x"| a3gen["Scan.hs"]
        a3gen -. "byte for byte (D57)" .- a3tar["alex 3.2.7.4's<br/>shipped Scan.hs"]
    end
    mhs["mhs"] --> c1
    mhs --> hb
    mhs --> hddc
    mhs --> aA
    hb -->|"Parser.y"| aA
    c2 -->|"cpphs --noline<br/>GenericTemplate"| hb
    c2 --> hddc
```

## 4. GHC 6.2.2 as the Nix derivation graph

Edges are the inputs of each `ghc622/*.nix`; stdenv, python3, perl and
gmp are omitted, and an edge into a box stands for one into each derivation
in it. `ghc622/default.nix` says why there are this many steps. This
one is drawn in the D2 diagram language with the TALA layout, not Mermaid: the source is
`diagrams/ghc622-derivations.d2`, and the render command is in its header.

![GHC 6.2.2 derivation graph](diagrams/ghc622-derivations.svg)

## 5. What is compared with what

The `compare3`, `compare4` and `compare5` targets of `build/Makefile`, and
[ghc622/README.md](ghc622/README.md#what-does-not-work)'s "What does not work" item 1. `stageN/*.hc` is what the stage N-1
compiler emitted.

```mermaid
flowchart LR
    s1["stage 1<br/>mhs-built, shims"] -->|compiles| s2["stage 2 .hc + ghc"]
    s2 -->|compiles| s3["stage 3 .hc + ghc-stage3"]
    s3 -->|compiles| s4["stage 4 .hc + ghc-stage4"]
    s4 -->|compiles| s5["stage 5 .hc"]
    s2 -. "compare3: differ<br/>(shim FastString uniques<br/>change local names and order)" .- s3
    s3 -. "compare4: 218/220 .hc identical,<br/>all 220 .hi identical,<br/>2 differences explained (D51)" .- s4
    s4 -. "compare5: 220/220 .hc identical<br/>the fixed point" .- s5
    s3 -. "binaries ghc-stage3 vs ghc-stage4:<br/>38 bytes (build-id, Pretty float word,<br/>one swapped SRT)" .- s4
```

## 6. The road past 6.2.2

Every GHC below is built (`ghcNN/`, [DECISIONS.md](DECISIONS.md) [D52](DECISIONS.md#d52--622-builds-itself-with-its-own-build-system-every-ghc-before-80-gets-gmp-612)-[D54](DECISIONS.md#d54--one-hadrian-derivation-for-9124-and-9141), [D61](DECISIONS.md#d61--the-chain-skips-844-902-and-984)). The floor
under each release is the minimum boot compiler its `configure.ac` accepts.
It is configure's check only. Three floors are lowered, with a few patches
each, so that 8.4.4, 9.0.2 and 9.8.4 are skipped; for 9.14.1 the floor is
stale the other way: its configure says 9.6, its stage-0 build needs 9.10's
ghc-internal, so 9.12.4 is in the chain.

```mermaid
flowchart LR
    g622["6.2.2"] --> g66["6.6<br/>≥ 5.04"] --> g610["6.10.4<br/>≥ 6.4"] --> g612["6.12.3<br/>≥ 6.8"] --> g742["7.4.2<br/>≥ 6.12"] --> g784["7.8.4<br/>≥ 7.4"] --> g802["8.0.2<br/>≥ 7.8"] --> g884["8.8.4<br/>≥ 8.4, lowered to 8.0"] --> g948["9.4.8<br/>≥ 9.0, lowered to 8.8<br/>make kept for a boot < 9.1"] --> g9124["9.12.4<br/>≥ 9.6, lowered to 9.4<br/>Hadrian"] --> g9141["9.14.1<br/>configure: ≥ 9.6<br/>stage 0: ≥ 9.10"]
    subgraph g66parts["built by 6.2.2 for 6.6"]
        h116["happy 1.16<br/>seedless fixed point"] --> a210["alex 2.1.0<br/>Scan.hs by fixed point,<br/>checked from D57's<br/>hand-written scanner"]
    end
    g66parts --> g66
```
