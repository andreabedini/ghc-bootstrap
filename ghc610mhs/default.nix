# GHC 6.10.4's compiler compiled by MicroHs, without GHC 6.2.2 or 6.6:
# a probe of a shorter chain, Hugs -> MicroHs -> 6.10.4. The steps are
# attributes of the finished compiler.
#
#   nix-build -A ghc610mhs.mhs    the chain's mhs plus four fixes (mhs.nix)
#   nix-build -A ghc610mhs        the compiler, linked and installed (ghc.nix)
#   nix-build -A ghc610mhs.tree   the source tree, edited, configured and its
#                                 generated files made, with no GHC (tree.nix)
#   nix-build -A ghc610mhs.hc     the compiler as C, by mhs (hc.nix)
#   nix-build -A ghc610mhs.ghcPrim  libraries/ghc-prim, by that compiler (ghc-prim.nix)
#   nix-build -A ghc610mhs.rts    the runtime system, by the tree's rts/Makefile with it (rts.nix)
#   nix-build -A ghc610mhs.integer, .base  those libraries, by it (library.nix)
#   nix-build -A ghc610mhs.inst   it installed with them; compiles and runs test/Hello.hs (inst.nix)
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
    rts = self.callPackage ./rts.nix { };
    library = self.callPackage ./library.nix { };
    integer = self.library {
      name = "integer";
      version = "0.1.0.1";
      dir = "integer-gmp";
      extensions = [ "CPP" "MagicHash" "UnboxedTuples" "ForeignFunctionInterface" "UnliftedFFITypes" ];
      deps = [ self.ghcPrim ];
    };
    base = self.library {
      name = "base";
      version = "4.1.0.0";
      extensions = [
        "CPP" "MagicHash" "ExistentialQuantification" "Rank2Types" "ScopedTypeVariables"
        "UnboxedTuples" "ForeignFunctionInterface" "UnliftedFFITypes" "DeriveDataTypeable"
        "GeneralizedNewtypeDeriving" "FlexibleInstances" "StandaloneDeriving" "PatternGuards"
        "EmptyDataDecls"
      ];
      deps = [ self.ghcPrim self.integer ];
      cSources = map (c: "cbits/${c}.c") [
        "PrelIOUtils" "WCsubst" "Win32Utils" "consUtils" "dirUtils" "inputReady" "selectUtils"
      ];
      includeDirs = [ "include" ];
      includes = [ "HsBase.h" ];
      installIncludes = [ "HsBase.h" "HsBaseConfig.h" "WCsubst.h" "dirUtils.h" "consUtils.h" "Typeable.h" ];
      # base's own configure writes include/HsBaseConfig.h, with the C flags
      # a 2026 gcc needs for its 2009 tests (else C types it cannot size
      # become NotReallyAType); its one .hsc file goes through the tree's
      # hsc2hs, with the __GLASGOW_HASKELL__ that ghc would define for it
      preBuild = ''
        CFLAGS="-std=gnu89 -fpermissive -w" sh ./configure
        ! grep NotReallyAType include/HsBaseConfig.h
        ${self.tree}/utils/hsc2hs/hsc2hs --cflag=-std=gnu89 --cflag=-w \
          --cflag=-D__GLASGOW_HASKELL__=610 \
          -Iinclude -I${self.tree}/includes System/CPUTime.hsc
      '';
    };
    inst = self.callPackage ./inst.nix { libraries = [ self.ghcPrim self.integer self.base ]; };
  });
in
parts.ghc // { inherit (parts) mhs tree hc ghcPrim rts integer base inst; }
