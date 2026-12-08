# GHC 9.4.8 built by the chain's GHC 8.8.4 (ghc88): configure and make.
# 9.4 is the last release that carries the make build system, and it keeps
# it only for a boot compiler older than 9.1 (configure.ac's
# MaxBootWithMakeGhcVersion, "Note [Support for building ghc 9.4 with the
# make build system]"), which an 8.8.4 is; nixpkgs 23.11 and Guix both build
# 9.4 this way. Registerised with the native code generator (via C with
# `registerised = false`), GHCi, static only. 9.4.8 asks for a 9.0 or
# later as the bootstrapping compiler; the floor is lowered to 8.8 and the
# patches below stand in for what 8.8.4 lacks, all of it from 8.10
# (README.md says how this was checked). 8.10, 9.0 and 9.2 are skipped.
# The tarball's parsers and lexers are regenerated from their grammars
# (common/regen-parsers.sh) with happy 1.20.1.1 and alex 3.2.7.4 (9.4 asks
# for 1.20 and >= 3.2.6); so is Cabal's lexer (templates/Lexer.x). The
# compiler, genprimopcode and hpc also declare `build-tool-depends: alex >=
# 3.2.6, happy >= 1.20.0`, which ghc-cabal checks at configure: happy
# 1.20.1.1 compiled by the chain's 8.8.4 (happy120.nix), alex 3.2.7.4 by its
# 7.4.2 (ghc74/alex327.nix).
#
# GhcWithInterpreter = YES and GhcWithSMP = YES, as from 8.8 (ghc88/default.nix
# says why).
#
# --with-gmp-includes/--with-gmp-libraries as nixpkgs passes them: from 9.0
# ghc-bignum records a GMP library directory only when told one. Without it
# the installed compiler cannot link outside Nix (-lgmp not found) once its
# settings name the Nix gcc wrapper by store path, as 9.4's do: that linker
# searches no /lib64. (Settings that say "gcc", up to 9.0, resolve it on
# PATH and find the host's libgmp.)
#
# Non-PIE (D41) through the cc wrapper. Output: an installed GHC
# 9.4.8, bin/ghc.
{ stdenv
, fetchurl
, perl
, python3   # rts/gen_event_types.py
, gmp
, ncurses
, ghc88
, happy120
, ghc74            # for alex327
, registerised ? true
}:

stdenv.mkDerivation {
  pname = "ghc" + (if registerised then "-registerised" else "");
  version = "9.4.8";
  src = fetchurl {
    url = "https://downloads.haskell.org/~ghc/9.4.8/ghc-9.4.8-src.tar.xz";
    sha256 = "0bf407eb67fe3e3c24b0f4c8dea8cb63e07f63ca0f76cf2058565143507ab85e";
  };
  nativeBuildInputs = [ perl python3 ghc88 happy120 ghc74.alex327 ];
  buildInputs = [ gmp ncurses ];
  hardeningDisable = [ "all" ];
  dontStrip = true;
  env = ghc88.nonPie;
  passthru = { inherit (ghc88) nonPie; };

  # Upstream d61f7428 (#21478) as Guix carries it for 9.0-9.4: the make
  # build system linked rts/StgCRunAsm.S into the RTS on every architecture,
  # and on x86-64 that object is empty and carries no .note.GNU-stack, so
  # with a binutils before 2.44 every program linked against the RTS was
  # marked as needing an executable stack. Hadrian never had the problem;
  # make never got the fix. The commit as it is on GitLab is a no-op: its
  # ifneq joins the four $(findstring ...) with spaces, so the compared
  # string is never empty; Guix's copy removes the spaces, and so does this
  # one (checked with a two-line Makefile and by finding StgCRunAsm.o in
  # the libHSrts.a of a 9.0.2 built with the GitLab text).
  patches = [
    ./StgCRunAsm-only-when-needed.patch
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

  postPatch = ''
    patchShebangs .
    substituteInPlace configure configure.ac \
      --replace-fail 'MinBootGhcVersion="9.0"' 'MinBootGhcVersion="8.8"'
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
    ./configure --prefix=$out GHC=${ghc88}/bin/ghc CC=gcc \
      --with-gmp-includes=${gmp.dev}/include --with-gmp-libraries=${gmp}/lib \
      CFLAGS="-std=gnu11 -w"
    grep -q 'GHC=${ghc88}/bin/ghc' config.log
    grep -Eq '^HAPPY[[:space:]]*=[[:space:]]*${happy120}/bin/happy$' mk/config.mk
    grep -Eq '^ALEX[[:space:]]*=[[:space:]]*${ghc74.alex327}/bin/alex$' mk/config.mk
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
    # ghc-bignum must know where libgmp is, or nothing links outside Nix
    $out/bin/ghc-pkg field ghc-bignum library-dirs | grep -q '${gmp}/lib'
    # the StgCRunAsm patch: no StgCRunAsm.o in the RTS, no executable stack
    ar t $out/lib/*/rts/libHSrts.a | grep -q StgCRun.o
    ! ar t $out/lib/*/rts/libHSrts.a | grep -q StgCRunAsm.o
    readelf -lW t/t3 | grep -E 'GNU_STACK.* RW ' > /dev/null
    $out/bin/ghc --numeric-version | grep -qx 9.4.8
  '';
}
