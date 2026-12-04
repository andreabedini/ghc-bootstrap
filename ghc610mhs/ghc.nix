# The compiler linked and installed: hc.nix's C with the MicroHs runtime of
# mhs.nix, cbits/ (the C functions the compiler's foreign imports need that
# MicroHs's runtime lacks) and 6.10.4's own md5.c and WCsubst.c. The
# runtime's config.h gets WANT_OVERFLOW 0: GHC's Haskell is written against
# wrap-around Int (its hash functions multiply until they overflow).
# Non-PIE (DECISIONS.md D41).
#
# Output: bin/ghc, which runs lib/ghc-6.10.4/ghc with -B pointing at its
# topdir: package.conf with only the rts package (the tree's includes/ and
# rts/ as its include directories, for the #includes of the C it emits),
# extra-gcc-opts with -fwrapv, and unlit for literate sources.
# No library is installed: each library's derivation gives its
# package.conf.entry for the next one's package.conf.
{ stdenv, mhs, tree, hc }:

stdenv.mkDerivation {
  pname = "ghc-mhs";
  version = "6.10.4";
  dontUnpack = true;
  hardeningDisable = [ "all" ];
  dontStrip = true;

  buildPhase = ''
    runHook preBuild
    T=${tree}
    mkdir rtconf
    sed 's/^#define WANT_OVERFLOW 1/#define WANT_OVERFLOW 0/' \
      ${mhs}/src/runtime/unix/config.h > rtconf/config.h
    grep -q '^#define WANT_OVERFLOW 0' rtconf/config.h
    cc -c -O2 -w -fno-pie -I$T/includes -I$T/compiler/utils $T/compiler/utils/md5.c -o md5.o
    cc -c -O2 -w -fno-pie -I$T/libraries/base/include $T/libraries/base/cbits/WCsubst.c -o WCsubst.o
    cc -w -O3 -fno-pie -no-pie -Irtconf -I${mhs}/src/runtime -I${mhs}/src/runtime/unix \
       -D__MHS__ -include ${./cbits/cbits610.h} \
       ${mhs}/src/runtime/main.c ${mhs}/src/runtime/eval.c ${./cbits/cbits610.c} \
       ${hc}/ghc610.c md5.o WCsubst.o -lm -o ghc
    cc -O2 -w -std=gnu89 -fno-pie -no-pie $T/utils/unlit/unlit.c -o unlit
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    L=$out/lib/ghc-6.10.4
    install -Dm755 ghc $L/ghc
    install -Dm755 unlit $L/unlit
    # what an unregisterised driver takes from it: -fwrapv for the C it
    # emits (DriverPipeline's filter), which counts on wrap-around arithmetic
    echo "-fwrapv" > $L/extra-gcc-opts
    cat > $L/package.conf <<EOF
    [InstalledPackageInfo {package = PackageIdentifier {pkgName = PackageName "rts", pkgVersion = Version {versionBranch = [1,0], versionTags = []}}, license = BSD3, exposed = True, exposedModules = [], hiddenModules = [], importDirs = [], libraryDirs = ["${tree}/rts"], hsLibraries = ["HSrts"], extraLibraries = ["m","gmp","dl","rt"], extraGHCiLibraries = [], includeDirs = ["${tree}/includes","${tree}/rts"], includes = ["Stg.h"], hugsOptions = [], ccOptions = [], ldOptions = [], frameworkDirs = [], frameworks = [], haddockInterfaces = [], haddockHTMLs = [], depends = []}]
    EOF
    mkdir -p $out/bin
    cat > $out/bin/ghc <<EOF
    #!/bin/sh
    exec $L/ghc -B$L "\$@"
    EOF
    chmod +x $out/bin/ghc
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    $out/bin/ghc --version
    $out/bin/ghc --info | head -5
  '';
}
