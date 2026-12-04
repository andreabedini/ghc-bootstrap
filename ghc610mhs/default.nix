# GHC 6.10.4's compiler compiled by MicroHs, without GHC 6.2.2 or 6.6:
# a probe of a shorter chain, Hugs -> MicroHs -> 6.10.4. The steps are
# attributes of the finished compiler.
#
#   nix-build -A ghc610mhs.mhs    the chain's mhs plus three fixes (mhs.nix)
#   nix-build -A ghc610mhs        the compiler, linked and installed (ghc.nix)
#   nix-build -A ghc610mhs.tree   the source tree, edited, configured and its
#                                 generated files made, with no GHC (tree.nix)
#   nix-build -A ghc610mhs.hc     the compiler as C, by mhs (hc.nix)
#   nix-build -A ghc610mhs.ghcPrim  libraries/ghc-prim, by that compiler (ghc-prim.nix)
{ lib
, newScope
, ghc66
, mhs
}:

let
  parts = lib.makeScope newScope (self: {
    mhs = self.callPackage ./mhs.nix { inherit mhs; };
    tree = self.callPackage ./tree.nix { alex = ghc66.alex210ddc; };
    hc = self.callPackage ./hc.nix { };
    ghc = self.callPackage ./ghc.nix { };
    ghcPrim = self.callPackage ./ghc-prim.nix { };
  });
in
parts.ghc // { inherit (parts) mhs tree hc ghcPrim; }
