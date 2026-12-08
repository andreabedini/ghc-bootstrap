# GHC 8.8.4 built by the chain's GHC 8.0.2 (ghc80): configure and make,
# registerised with the native code generator (via C with `registerised =
# false`), GHCi, static only. 8.8.4 asks for an 8.4 or later as the
# bootstrapping compiler, GHC's rule of the two previous major releases;
# the floor is lowered to 8.0 and the patches below stand in for what 8.0.2
# lacks (README.md says how this was checked). 8.4 and 8.6 are skipped.
# The tarball's parsers and lexers are regenerated from their
# grammars (common/regen-parsers.sh) with 7.4.2's happy 1.19.5 and alex 3.2.7.4
# (8.8 asks for >= 1.19.4 and >= 3.1.7); so is Cabal's lexer (boot/Lexer.x).
#
# GhcWithInterpreter = YES and GhcWithSMP = YES from 8.8 on, the standard
# configuration (nixpkgs, Guix), after two upstream facts: 8.8.4's
# compiler/main/DynFlags.hs imports Foreign (Ptr) only `#if defined(GHCI)`
# but its stage-2 SHARED_GLOBAL_VAR needs Ptr whatever GHCI is, so a
# GHCi-less 8.8.4 does not compile ("Not in scope: type constructor or
# class `Ptr'", any boot compiler); and a NOSMP threaded RTS rejects -N and
# -qg as unknown options, while 9.12's Hadrian is linked with
# `-with-rtsopts=-I0 -qg`, so an SMP-less 9.4 cannot build 9.12. 6.x to 8.0
# keep NO: they only ever compile the next GHC.
#
# Non-PIE (D41) through the cc wrapper. Output: an installed GHC
# 8.8.4, bin/ghc.
{ stdenv
, fetchurl
, perl
, gmp
, ncurses
, ghc80
, ghc74            # for happy1195 and alex327
, registerised ? true
}:

stdenv.mkDerivation {
  pname = "ghc" + (if registerised then "-registerised" else "");
  version = "8.8.4";
  src = fetchurl {
    url = "https://downloads.haskell.org/~ghc/8.8.4/ghc-8.8.4-src.tar.xz";
    hash = "sha256-8FBeOLIjX/nxCQtR9E1sjv03EGjlprtCoqbYtntf/C0=";
  };
  nativeBuildInputs = [ perl ghc80 ghc74.happy1195 ghc74.alex327 ];
  buildInputs = [ gmp ncurses ];
  hardeningDisable = [ "all" ];
  dontStrip = true;
  env = ghc80.nonPie;
  passthru = { inherit (ghc80) nonPie; };

  patches = [
    # ghc-cabal's bootstrap compiles the in-tree filepath 1.4.2 but takes
    # MIN_VERSION_filepath from 8.0.2's 1.4.1, so Cabal defines an
    # isExtensionOf the module it imports already exports
    ./cabal-bootstrap-filepath.patch
    # template-haskell (stage 0) and the compiler ask for base >= 4.11
    # (GHC 8.4); 8.0.2 has base 4.9
    ./base-4.9-bounds.patch
    # what base 4.9 and containers 0.5.7 lack, mostly as 8.4.4 still had it:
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

  postPatch = ''
    patchShebangs .
    substituteInPlace configure --replace-fail 'fp_version2=8.4' 'fp_version2=8.0'
    substituteInPlace configure.ac --replace-fail '[-lt],[8.4]' '[-lt],[8.0]'
    # The tarball's parsers and lexers are happy and alex output; put them
    # back under their grammars (shipped as .source files) so the build
    # regenerates them with the happy and alex above (common/regen-parsers.sh).
    SHIPPED=$NIX_BUILD_TOP/shipped sh ${../common/regen-parsers.sh}
    cat > mk/build.mk <<'EOF'
    GhcUnregisterised = ${if registerised then "NO" else "YES"}
    GhcWithNativeCodeGen = ${if registerised then "YES" else "NO"}
    GhcWithInterpreter = YES
    GhcWithSMP = YES
    GhcLibWays = v
    GhcRTSWays = thr
    DYNAMIC_BY_DEFAULT = NO
    DYNAMIC_GHC_PROGRAMS = NO
    DYNAMIC_TOO = NO
    BUILD_PROF_LIBS = NO
    SplitObjs = NO
    SplitSections = NO
    HADDOCK_DOCS = NO
    HSCOLOUR_SRCS = NO
    BUILD_SPHINX_HTML = NO
    BUILD_SPHINX_PDF = NO
    BUILD_MAN = NO
    GhcStage1HcOpts = -O
    GhcStage2HcOpts = -O${if registerised then " -fasm" else ""}
    GhcLibHcOpts = -O${if registerised then " -fasm" else ""}
    SRC_HC_OPTS = -H64m -O -optc-std=gnu11 -optc-w
    SRC_CC_OPTS += -std=gnu11 -w
    SRC_HSC2HS_OPTS += --cflag=-std=gnu11 --cflag=-w
    EOF
  '';
  configurePhase = ''
    ./configure --prefix=$out GHC=${ghc80}/bin/ghc CC=gcc \
      CFLAGS="-std=gnu11 -w"
    grep -q 'GHC=${ghc80}/bin/ghc' config.log
  '';
  preBuild = "ulimit -s unlimited; ulimit -c unlimited";   # cores reach the host's coredumpctl
  doCheck = true;
  checkPhase = ''
    runHook preCheck
    SHIPPED=$NIX_BUILD_TOP/shipped sh ${../common/cmp-regenerated.sh}
    runHook postCheck
  '';
  enableParallelBuilding = true;

  # common/test/T3.hs, compiled by the installed compiler with no extra flags.
  doInstallCheck = true;
  installCheckPhase = ''
    mkdir t; cp ${../common/test/T3.hs} t/T3.hs
    (cd t && $out/bin/ghc -v0 --make T3.hs -o t3 && ./t3 > out.txt)
    diff ${../common/test/T3.out} t/out.txt
    $out/bin/ghc --numeric-version | grep -qx 8.8.4
  '';
}
