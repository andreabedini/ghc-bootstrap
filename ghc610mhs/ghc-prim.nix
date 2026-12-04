# libraries/ghc-prim compiled by the mhs-built 6.10.4 (ghc.nix): each module
# one-shot, in dependency order, -O, through the driver's whole pipeline
# (Haskell to C, then gcc). GHC.Prim has no source to compile: the compiler
# knows it. GHC/PrimopWrappers.hs, which the tarball ships, is made again by
# the tree's genprimopcode, and must be the shipped one.
#
# Output: lib/ghc-prim/ with the interfaces, objects and libHSghc-prim.a,
# and package.conf.entry, its InstalledPackageInfo for a package.conf.
{ stdenv, tree, ghc }:

stdenv.mkDerivation {
  pname = "ghc-mhs-ghc-prim";
  version = "0.1.0.0";
  dontUnpack = true;
  hardeningDisable = [ "all" ];
  dontStrip = true;
  dontFixup = true;
  passthru.pkgid = "ghc-prim-0.1.0.0";

  buildPhase = ''
    runHook preBuild
    cp -r ${tree}/libraries/ghc-prim src; chmod -R u+w src; cd src
    ${tree}/utils/genprimopcode/genprimopcode --make-haskell-wrappers \
      < ${tree}/compiler/prelude/primops.txt > PrimopWrappers.hs
    cmp PrimopWrappers.hs GHC/PrimopWrappers.hs
    echo "GHC/PrimopWrappers.hs: genprimopcode's is the shipped one"
    for m in Generics Bool Ordering Tuple Unit Types PrimopWrappers IntWord32 IntWord64; do
      s=$(date +%s)
      ghc -c -O -optc-w -package-name ghc-prim -XCPP -XMagicHash -XForeignFunctionInterface \
        -XUnliftedFFITypes -XUnboxedTuples -XEmptyDataDecls -XNoImplicitPrelude \
        GHC/$m.hs
      echo "GHC.$m: $(( $(date +%s) - s )) s, $(wc -c < GHC/$m.o) bytes of object"
    done
    ar qs libHSghc-prim.a GHC/*.o
    runHook postBuild
  '';

  nativeBuildInputs = [ ghc ];

  installPhase = ''
    runHook preInstall
    L=$out/lib/ghc-prim
    mkdir -p $L/GHC
    cp GHC/*.hi $L/GHC/; cp libHSghc-prim.a $L/
    cat > $out/package.conf.entry <<EOF
    InstalledPackageInfo {package = PackageIdentifier {pkgName = PackageName "ghc-prim", pkgVersion = Version {versionBranch = [0,1,0,0], versionTags = []}}, license = BSD3, exposed = True, exposedModules = ["GHC.Prim","GHC.Bool","GHC.Generics","GHC.Ordering","GHC.PrimopWrappers","GHC.IntWord32","GHC.IntWord64","GHC.Tuple","GHC.Types","GHC.Unit"], hiddenModules = [], importDirs = ["$L"], libraryDirs = ["$L"], hsLibraries = ["HSghc-prim"], extraLibraries = [], extraGHCiLibraries = [], includeDirs = [], includes = [], hugsOptions = [], ccOptions = [], ldOptions = [], frameworkDirs = [], frameworks = [], haddockInterfaces = [], haddockHTMLs = [], depends = [PackageIdentifier {pkgName = PackageName "rts", pkgVersion = Version {versionBranch = [1,0], versionTags = []}}]}
    EOF
    runHook postInstall
  '';
}
