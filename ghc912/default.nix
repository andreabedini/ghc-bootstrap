# GHC 9.12.4 built by the chain's GHC 9.4.8 (ghc94) with Hadrian
# (common/hadrian-ghc.nix). 9.12.4 asks for a 9.6 or later as the
# bootstrapping compiler; the floor is lowered to 9.4 and two patches stand
# in for what 9.4.8's base 4.17 lacks (README.md says how this was
# checked). 9.6, 9.8 and 9.10 are skipped. 9.14.1's configure accepts a 9.6
# too, but its stage-0 ghci needs the boot compiler's ghc-internal, which
# exists from 9.10 on (ghc914), so 9.12.4 sits between 9.4.8 and 9.14.1.
#
# 9.12.4's hadrian/bootstrap/ has plans for boot compilers from 9.6.1 to
# 9.12.2, none for 9.4. plan-bootstrap-9_4_8.json is cabal-install's plan
# for Hadrian with the chain's 9.4.8, at the index-state 9.12.4's
# hadrian/cabal.project pins, turned into a bootstrap plan by
# plan-from-cabal.py:
#
#   cd hadrian && cabal build --dry-run hadrian --flags=-selftest \
#     -w <9.4.8>/bin/ghc --with-ghc-pkg <9.4.8>/bin/ghc-pkg
#   python3 ../../ghc912/plan-from-cabal.py dist-newstyle/cache/plan.json \
#     > plan-bootstrap-9_4_8.json
#
# Of the patches nixpkgs applies to 9.12.4 none is for x86-64 Linux with
# glibc: include-modern-utimbuf is Windows-only, the adjustor stack overrun
# is i386, ELF64_ST_VISIBILITY is in glibc 2.42's elf.h, the rest are
# PowerPC, docs or JavaScript.
#
# LANG: of the Hadrian-built GHCs' grammars only 9.12.4's Parser.y has non-ASCII
# text (two `EpUniToken "::" "∷"` types), and happy 1.20 reads its input in
# the locale's encoding, which in the build sandbox is ASCII:
# "hGetContents: invalid argument (invalid byte sequence)".
{ callPackage, ghc94, ghc74 }:
((callPackage ../common/hadrian-ghc.nix { }) {
  version = "9.12.4";
  sha256 = "02d1ee5080acf00e135b93b238f09015b06ff27254cde59669cf57c42c2bee43";
  bootGhc = ghc94;
  happy = ghc94.happy120;
  alex = ghc74.alex327;
  plan = ./plan-bootstrap-9_4_8.json;
  patches = [
    # stage 0 compiles ghc-internal's TH modules into ghc-boot-th-next; one
    # uses liftA2 unqualified, which the Prelude exports from base 4.18 (9.6)
    ./th-liftA2-base-4.17.patch
    # the stage-1 compiler's string lexer takes minimum from Data.Foldable1,
    # which is base 4.18 (9.6)
    ./parser-foldable1-base-4.17.patch
  ];
}).overrideAttrs (o: {
  env = o.env // { LANG = "C.UTF-8"; };
  postPatch = ''
    substituteInPlace configure configure.ac \
      --replace-fail 'MinBootGhcVersion="9.6"' 'MinBootGhcVersion="9.4"'
  '' + o.postPatch;
})
