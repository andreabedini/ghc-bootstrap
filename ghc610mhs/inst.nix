# The mhs-built compiler (ghc.nix) installed with the libraries built so
# far: its topdir's package.conf lists the runtime system (rts.nix) and the
# libraries' entries, so it compiles and links programs. The install check
# compiles test/Hello.hs and compares what it prints with test/Hello.out.
# Programs are linked non-PIE (DECISIONS.md D41) by -optl-no-pie, which the
# wrapper passes.
{ stdenv, lib, gmp612, ghc, rts, libraries }:

stdenv.mkDerivation {
  pname = "ghc-mhs-inst";
  version = "6.10.4";
  dontUnpack = true;
  buildInputs = [ gmp612 ];
  hardeningDisable = [ "all" ];
  dontStrip = true;
  passthru = { inherit libraries; };

  installPhase = ''
    runHook preInstall
    L=$out/lib/ghc-6.10.4
    mkdir -p $L $out/bin
    for f in ghc unlit extra-gcc-opts; do ln -s ${ghc}/lib/ghc-6.10.4/$f $L/$f; done
    {
      echo "["
      sep=""
      for d in ${rts} ${lib.concatStringsSep " " libraries}; do
        printf '%s' "$sep"; cat $d/package.conf.entry; sep=","
      done
      echo "]"
    } > $L/package.conf
    cat > $out/bin/ghc <<EOF
    #!/bin/sh
    exec $L/ghc -B$L -optl-no-pie "\$@"
    EOF
    chmod +x $out/bin/ghc
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    mkdir t; cp ${./test/Hello.hs} t/Hello.hs
    (cd t && $out/bin/ghc -v0 -optc-w --make Hello.hs -o hello && ./hello > out.txt)
    cat t/out.txt
    diff ${./test/Hello.out} t/out.txt
  '';
}
