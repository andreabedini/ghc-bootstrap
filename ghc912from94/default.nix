# GHC 9.12.4 built by the chain's GHC 9.4.8 with Hadrian, skipping 9.8.4: a
# probe of a shorter chain, not part of it. 9.12.4's configure asks for 9.6
# or later; the floor is lowered to 9.4, and the patches below stand in for
# what 9.4 lacks. README.md says how it went.
#
#   nix-build -A ghc912from94           GHC 9.12.4 by 9.4.8 (common/hadrian-ghc.nix)
#   nix-build -A ghc912from94.control   the control: the chain's 9.12.4 (booted by
#                                       9.8.4) with the same source patches; its
#                                       install should equal ghc912from94's but
#                                       for the boot compiler's traces
#
# 9.12.4's hadrian/bootstrap/ has no plan for a 9.4 boot compiler.
# plan-bootstrap-9_4_8.json is cabal-install's plan for Hadrian with the
# chain's 9.4.8, at the index-state 9.12.4's hadrian/cabal.project pins,
# turned into a bootstrap plan by plan-from-cabal.py:
#
#   cd hadrian && cabal build --dry-run hadrian --flags=-selftest \
#     -w <9.4.8>/bin/ghc --with-ghc-pkg <9.4.8>/bin/ghc-pkg
#   python3 ../../ghc912from94/plan-from-cabal.py dist-newstyle/cache/plan.json
#
# LANG as in ghc912 (9.12.4's Parser.y has non-ASCII text).
{ callPackage, ghc94, ghc74, ghc912 }:
let
  sourcePatches = [
    # stage 0 compiles ghc-internal's TH modules into ghc-boot-th-next; one
    # uses liftA2 unqualified, which the Prelude exports from base 4.18 (9.6)
    ./th-liftA2-base-4.17.patch
    # the stage-1 compiler's string lexer takes minimum from Data.Foldable1,
    # which is base 4.18 (9.6)
    ./parser-foldable1-base-4.17.patch
  ];
  ghc = ((callPackage ../common/hadrian-ghc.nix { }) {
    version = "9.12.4";
    sha256 = "02d1ee5080acf00e135b93b238f09015b06ff27254cde59669cf57c42c2bee43";
    bootGhc = ghc94;
    happy = ghc94.happy120;
    alex = ghc74.alex327;
    plan = ./plan-bootstrap-9_4_8.json;
    patches = sourcePatches;
  }).overrideAttrs (o: {
    pname = "ghc-from-9.4";
    env = o.env // { LANG = "C.UTF-8"; };
    postPatch = ''
      substituteInPlace configure configure.ac \
        --replace-fail 'MinBootGhcVersion="9.6"' 'MinBootGhcVersion="9.4"'
    '' + o.postPatch;
    # a probe: keep going past a failure, to see every package that fails
    buildPhase = builtins.replaceStrings [ "--docs=none binary-dist-dir" ]
      [ "--docs=none --keep-going binary-dist-dir" ] o.buildPhase;
  });
  control = ghc912.overrideAttrs (o: {
    pname = o.pname + "-control";
    patches = (o.patches or [ ]) ++ sourcePatches;
  });
in
ghc // { inherit control; }
