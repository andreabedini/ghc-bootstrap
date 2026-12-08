# GHC 9.4.8 built by the chain's GHC 8.8.4, skipping 9.0.2: a probe of a
# shorter chain, not part of it. 9.4.8's configure asks for 9.0 or later;
# the floor is lowered to 8.8 and three patches stand in for what 8.8 lacks
# (all of it from 8.10). README.md has the comparison with .control.
#
#   nix-build -A ghc94from88           GHC 9.4.8 by 8.8.4 (ghc94/ghc.nix, with the
#                                      floor lowered to 8.8)
#   nix-build -A ghc94from88.happy120  happy 1.20.1.1 by 8.8.4 (ghc94/happy120.nix)
#   nix-build -A ghc94from88.control   the control: the chain's 9.4.8 (booted by
#                                      9.0.2) with the same source patches; its
#                                      install should equal ghc94from88's but for
#                                      the boot compiler's traces
#
# The chain's ghc94 recipes (ghc94/ghc.nix, ghc94/happy120.nix) are called
# here with 8.8.4 in place of 9.0.2, so the chain's hashes are untouched;
# only the boot compiler, the happy it builds and the configure floor change.
{ callPackage
, ghc88
, ghc94
}:

let
  happy120 = callPackage ../ghc94/happy120.nix { ghc90 = ghc88; };
  sourcePatches = [
    # template-haskell is built at stage 0; two standalone kind
    # signatures (GHC 8.10) become an inline kind annotation and an
    # inferred kind
    ./template-haskell-no-saks.patch
    # the stage-1 compiler: the lexer's ParseResult is a newtype over an
    # unboxed sum with POk/PFailed as pattern synonyms (UnliftedNewtypes,
    # GHC 8.10); back to a data type with those two constructors
    ./parser-result-data.patch
    # primitives 8.8's ghc-prim lacks, seen only at stage 0 (ghc-heap) and
    # by the stage-1 compiler: the closureSize# primop (unused by the
    # compiler and ghci) and the Int32Rep/Word32Rep constructors (never
    # met by a compiler running on 8.8's runtime); CPP-guarded
    ./ghc-prim-0.5-primitives.patch
  ];
  ghc = (callPackage ../ghc94/ghc.nix { ghc90 = ghc88; inherit happy120; }).overrideAttrs (old: {
    pname = old.pname + "-from-8.8";
    patches = old.patches ++ sourcePatches;
    # a probe: keep going past a failure, to see every package that fails
    buildFlags = [ "-k" ];
    postPatch = ''
      substituteInPlace configure configure.ac \
        --replace-fail 'MinBootGhcVersion="9.0"' 'MinBootGhcVersion="8.8"'
    '' + old.postPatch;
  });
  control = (callPackage ../ghc94/ghc.nix { inherit (ghc94) happy120; }).overrideAttrs (old: {
    pname = old.pname + "-control";
    patches = old.patches ++ sourcePatches;
  });
in
ghc // { inherit happy120 control; }
