# GHC 8.8.4 built by the chain's GHC 8.0.2, skipping 8.4.4: a probe of a
# shorter chain, not part of it. 8.8.4's configure asks for 8.4 or later;
# the floor is lowered to 8.0 and the patches below stand in for what 8.0
# lacks. README.md has the comparison with .control.
#
#   nix-build -A ghc88from80           GHC 8.8.4 by 8.0.2 (ghc88/ghc.nix, with the
#                                      floor lowered to 8.0)
#   nix-build -A ghc88from80.control   the control: the chain's 8.8.4 (booted by
#                                      8.4.4) with the same source patches; its
#                                      install should equal ghc88from80's but for
#                                      the boot compiler's traces
#
# The chain's recipe (ghc88/ghc.nix) is called here with 8.0.2 in place of
# 8.4.4, so the chain's hashes are untouched; only the boot compiler and the
# configure floor change. The happy and alex that regenerate 8.8.4's parsers
# are 7.4.2's, whichever GHC boots it.
{ callPackage
, ghc80
}:

let
  sourcePatches = [
    # ghc-cabal's bootstrap compiles the in-tree filepath 1.4.2 with the
    # boot compiler's MIN_VERSION_filepath (8.0.2 has 1.4.1), so Cabal
    # defines an isExtensionOf the imported module already exports
    ./cabal-bootstrap-filepath.patch
    # template-haskell (stage 0) and the compiler ask for base >= 4.11
    # (GHC 8.4); 8.0.2 has base 4.9
    ./base-4.9-bounds.patch
    # what base 4.9 and containers 0.5.7 lack, as 8.4.4 still had it:
    # GHC.IO.Handle.Lock, Type.Reflection, plusForeignPtr, Semigroup in the
    # Prelude, Eq1 IntMap, the old RuntimeRep constructors
    ./base-4.9-compat.patch
    # 8.0 names the bindings of a derived Data instance after the type
    # constructor alone, so HsInstances' per-pass instances clash: one
    # module per pass
    ./hsinstances-per-pass.patch
    # XListPat GhcRn names SyntaxExpr through HsExpr's hs-boot file, which
    # makes 8.0 panic (#14396, cited in HsPat itself): move it into HsExpr
    ./listpat-rn-ticket-14396.patch
  ];
  ghc = (callPackage ../ghc88/ghc.nix { ghc84 = ghc80; }).overrideAttrs (old: {
    pname = old.pname + "-from-8.0";
    patches = (old.patches or [ ]) ++ sourcePatches;
    # a probe: keep going past a failure, to see every package that fails
    buildFlags = [ "-k" ];
    postPatch = ''
      substituteInPlace configure --replace-fail 'fp_version2=8.4' 'fp_version2=8.0'
      substituteInPlace configure.ac --replace-fail '[-lt],[8.4]' '[-lt],[8.0]'
    '' + old.postPatch;
  });
  control = (callPackage ../ghc88/ghc.nix { }).overrideAttrs (old: {
    pname = old.pname + "-control";
    patches = (old.patches or [ ]) ++ sourcePatches;
  });
in
ghc // { inherit control; }
