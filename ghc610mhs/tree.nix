# GHC 6.10.4's source tree, ready for mhs to compile its compiler, without
# any GHC:
#
#  - tree.diff, the compiler's source edits for mhs (README.md), and
#    utils.patch, genprimopcode's and hsc2hs's;
#  - the parsers and lexers regenerated from their grammars
#    (../common/regen-parsers.sh) with the chain's happy 1.19.5 and alex
#    2.1.0, both compiled by mhs: happy with no flags and alex without -g,
#    so they are portable Haskell;
#  - configure, with a stand-in for the GHC it asks for (stub/), and a pwd
#    for the one it would have compiled;
#  - the generated headers and modules a build makes before compiling the
#    compiler (includes/, main/Config.hs, the primop tables,
#    stage1/ghc_boot_platform.h, parser/Parser.y, utils/Fingerprint.hs),
#    with genprimopcode and hsc2hs compiled by mhs;
#  - hsboot/, the .lhs-boot files as .hs-boot (mhs looks only for those).
#
# Output: the tree; utils/genprimopcode/genprimopcode and
# utils/hsc2hs/hsc2hs are the mhs-compiled tools.
{ stdenv
, fetchurl
, perl
, python3
, mhs
, cpphs
, happy
, alex
, gmp612
, ncurses
}:

stdenv.mkDerivation {
  pname = "ghc-6.10.4-mhs-tree";
  version = "6.10.4";
  src = fetchurl {
    url = "https://downloads.haskell.org/~ghc/6.10.4/ghc-6.10.4-src.tar.bz2";
    sha256 = "d66a8e52572f4ff819fe5c4e34c6dd1e84a7763e25c3fadcc222453c0bd8534d";
  };
  patches = [ ./tree.diff ./utils.patch ];
  patchFlags = [ "-p1" "-s" ];
  nativeBuildInputs = [ perl python3 mhs cpphs happy alex ];
  buildInputs = [ gmp612 ncurses ];
  hardeningDisable = [ "all" ];
  dontStrip = true;
  dontFixup = true;

  postPatch = ''
    patchShebangs .
    SHIPPED=$NIX_BUILD_TOP/shipped sh ${../common/regen-parsers.sh}
    # configure asks for a GHC (6.4 or later) and compiles utils/pwd with
    # it; nothing it configures for the compiler's own sources depends on
    # one. The stand-in answers the version questions as the compiler
    # being built would, and pwd is the shell's.
    mkdir -p $NIX_BUILD_TOP/stub
    cat > $NIX_BUILD_TOP/stub/ghc <<'EOF'
    #!/bin/sh
    case "$1" in
      --version) echo "The Glorious Glasgow Haskell Compilation System, version 6.10.4" ;;
      --numeric-version) echo 6.10.4 ;;
      *) echo "stub ghc: $*" >&2; exit 1 ;;
    esac
    EOF
    chmod +x $NIX_BUILD_TOP/stub/ghc
    printf '#!/bin/sh\npwd\n' > utils/pwd/pwd; chmod +x utils/pwd/pwd
    cat > mk/build.mk <<'EOF'
    GhcUnregisterised = YES
    GhcWithNativeCodeGen = NO
    GhcWithInterpreter = NO
    GhcWithSMP = NO
    EOF
  '';

  configurePhase = ''
    runHook preConfigure
    ./configure --with-ghc=$NIX_BUILD_TOP/stub/ghc --with-gcc=gcc \
      CFLAGS="-std=gnu89 -fpermissive -w"
    runHook postConfigure
  '';

  buildPhase = ''
    runHook preBuild
    ulimit -s unlimited 2>/dev/null || ulimit -s 4000000
    make -C utils/mkdependC boot all
    make -C utils/mkdirhier boot all
    make -C includes boot all

    echo "== genprimopcode, by mhs =="
    (cd utils/genprimopcode
     alex Lexer.x -o Lexer.hs
     happy Parser.y -o Parser.hs
     mhs -XCPP -I../../includes -i. -i${../common/shims} -i${../ghc622/shims-h98} \
        Main -ogenprimopcode.c
     cc -w -O1 -fno-pie -no-pie -I${mhs}/src/runtime -I${mhs}/src/runtime/unix \
        ${mhs}/src/runtime/main.c ${mhs}/src/runtime/eval.c genprimopcode.c -lm \
        -o genprimopcode)

    echo "== hsc2hs, by mhs =="
    # __GLASGOW_HASKELL__=602: the branch that runs the C program through
    # system, not System.Process's runProcess.
    (cd utils/hsc2hs
     cat > Paths_hsc2hs.hs <<EOF
    module Paths_hsc2hs (version, getDataFileName) where
    import Data.Version
    version :: Version
    version = Version [0,67] []
    getDataFileName :: FilePath -> IO FilePath
    getDataFileName f = return ("$out/utils/hsc2hs/" ++ f)
    EOF
     mhs -XCPP -D__GLASGOW_HASKELL__=602 -i. -i${./hsc2hs} -i${./shims} \
        Main -ohsc2hs.c
     cc -w -O1 -fno-pie -no-pie -I${mhs}/src/runtime -I${mhs}/src/runtime/unix \
        ${mhs}/src/runtime/main.c ${mhs}/src/runtime/eval.c hsc2hs.c -lm -o hsc2hs)

    echo "== the compiler's generated files =="
    G=$PWD/utils/genprimopcode/genprimopcode
    (cd compiler
     mkdir -p stage1
     make stage=1 GENPRIMOP=$G main/Config.hs stage1/ghc_boot_platform.h \
       parser/Parser.y primop-data-decl.hs-incl primop-tag.hs-incl \
       primop-list.hs-incl primop-has-side-effects.hs-incl \
       primop-out-of-line.hs-incl primop-commutable.hs-incl \
       primop-needs-wrapper.hs-incl primop-can-fail.hs-incl \
       primop-strictness.hs-incl primop-primop-info.hs-incl
     for y in parser/Parser.y parser/ParserCore.y parser/HaddockParse.y \
              cmm/CmmParse.y main/ParsePkgConf.y; do
       happy $y -o ''${y%.y}.hs
     done
     for x in parser/Lexer.x parser/HaddockLex.x cmm/CmmLex.x; do
       alex $x -o ''${x%.x}.hs
     done
     ../utils/hsc2hs/hsc2hs --template=../utils/hsc2hs/template-hsc.h \
       --cflag=-std=gnu89 --cflag=-w -I. -Istage1 -I../includes \
       utils/Fingerprint.hsc)
    test -s compiler/utils/Fingerprint.hs
    python3 ${./unlit-boot.py} compiler hsboot
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    cd ..
    mv $sourceRoot $out
    runHook postInstall
  '';
}
