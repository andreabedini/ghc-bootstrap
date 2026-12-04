# A library of the tree compiled by the mhs-built compiler (ghc.nix), as its
# .cabal file describes it but without Cabal, the way 6.10.4's own build
# compiles its libraries: `ghc -M` writes the dependencies of the exposed
# modules (cabal-modules.py), and make runs one `ghc -c` per module. Not
# `ghc --make`: in one session that compiles both GHC.Word and the
# Foreign.Storable loop, 6.10.4 panics on base ("tcIfaceGlobal (local): not
# found: GHC.Word.W#"), the chain's 6.10.4 as much as this one. The C
# sources are compiled through the same driver, and the objects go in one
# archive.
# The libraries it depends on are given to the compiler as a package.conf
# of their entries. The package's own entry is written in ghc-pkg's input
# form and converted by pkgconf.py.
#
# Output: lib/<name>/ (interfaces, libHS<name>.a, installed headers in
# include/) and package.conf.entry; passthru.pkgid is <name>-<version>.
{ stdenv, lib, python3, gnumake, gmp612, tree, ghc }:

{ name
, version
, dir ? name                # under the tree's libraries/
, extensions
, deps ? [ ]
, cSources ? [ ]
, includeDirs ? [ ]         # relative to the package's source
, includes ? [ ]
, installIncludes ? [ ]     # from the first include directory
, extraLibraries ? [ ]
, preBuild ? ""
}:

stdenv.mkDerivation {
  pname = "ghc-mhs-${name}";
  inherit version;
  dontUnpack = true;
  nativeBuildInputs = [ python3 ghc gnumake ];
  buildInputs = [ gmp612 ];
  hardeningDisable = [ "all" ];
  dontStrip = true;
  dontFixup = true;
  passthru.pkgid = "${name}-${version}";

  buildPhase = ''
    runHook preBuild
    cp -r ${tree}/libraries/${dir} src; chmod -R u+w src; cd src
    ${preBuild}
    {
      echo "["
      sep=""
      for d in ${lib.concatStringsSep " " deps}; do
        printf '%s' "$sep"; cat $d/package.conf.entry; sep=","
      done
      echo "]"
    } > deps.conf
    python3 ${./cabal-modules.py} ${tree}/libraries/${dir}/*.cabal > modules
    echo "${name}: $(wc -l < modules) modules"
    flags="-O -optc-w -package-conf deps.conf -package-name ${name} -i.
      ${lib.concatMapStringsSep " " (e: "-X${e}") extensions}
      ${lib.concatMapStringsSep " " (d: "-I${d}") includeDirs}"
    start=$(date +%s)
    ghc -M -dep-makefile depend.mk $flags $(cat modules)
    cat > build.mk <<'EOF'
    include depend.mk
    %.o : %.hs
    	ghc -c $(FLAGS) $<
    %.o : %.lhs
    	ghc -c $(FLAGS) $<
    %.o-boot : %.hs-boot
    	ghc -c $(FLAGS) $<
    %.o-boot : %.lhs-boot
    	ghc -c $(FLAGS) $<
    %.hi : %.o
    	@:
    %.hi-boot : %.o-boot
    	@:
    EOF
    make -r -f build.mk -j$NIX_BUILD_CORES FLAGS="$(echo $flags)" $(sed 's|\.|/|g; s|$|.o|' modules)
    echo "${name}: compiled in $(( $(date +%s) - start )) s"
    for c in ${lib.concatStringsSep " " cSources}; do
      ghc -c $flags $c -o ''${c%.c}.o
    done
    find . -name '*.o' | sort > objects   # not the .o-boot files
    ar qs libHS${name}.a $(cat objects)
    echo "${name}: libHS${name}.a, $(wc -l < objects) objects"
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    L=$out/lib/${name}
    mkdir -p $L
    find . -name '*.hi' | while read -r f; do install -Dm644 "$f" "$L/$f"; done
    cp libHS${name}.a $L/
    ${lib.optionalString (installIncludes != [ ]) ''
      mkdir -p $L/include
      for h in ${lib.concatStringsSep " " installIncludes}; do
        cp ${builtins.head includeDirs}/$h $L/include/
      done
    ''}
    cat > package.desc <<EOF
    name: ${name}
    version: ${version}
    exposed-modules: $(tr '\n' ' ' < modules)
    import-dirs: $L
    library-dirs: $L
    hs-libraries: HS${name}
    extra-libraries: ${lib.concatStringsSep " " extraLibraries}
    include-dirs: ${lib.optionalString (installIncludes != [ ]) "$L/include"}
    includes: ${lib.concatStringsSep " " includes}
    depends: ${lib.concatMapStringsSep " " (d: d.pkgid) deps}
    EOF
    python3 ${./pkgconf.py} < package.desc > $out/package.conf.entry
    runHook postInstall
  '';
}
