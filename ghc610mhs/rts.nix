# The runtime system, libHSrts.a, by the tree's own rts/Makefile with the
# mhs-built compiler (ghc.nix) as HC: the Makefile compiles the C files
# through it too (UseGhcForCc), and the .cmm files are its Cmm parser's
# and code generator's work. AutoApply.cmm comes from genapply, compiled by
# mhs with genapply.patch and, as utils/genapply/Makefile does for an
# unregisterised build, -DNO_REGS: genapply takes its argument registers
# from MachRegs.h, and the compiled code passes every argument on the
# stack.
#
# The tree is copied to the directory configure ran in (/build/ghc-6.10.4,
# which mk/config.mk names), and build.mk gets the settings the chain's
# 6.10.4 build has: the vanilla way only, and the C flags a 2026 gcc needs.
# Output: lib/ (libHSrts.a, and libffi.a from the tree's libffi), include/
# (the tree's includes/, configured) and package.conf.entry.
{ stdenv, mhs, cpphs, perl, python3, gmp612, tree, ghc }:

stdenv.mkDerivation {
  pname = "ghc-mhs-rts";
  version = "6.10.4";
  dontUnpack = true;
  nativeBuildInputs = [ mhs cpphs perl python3 ghc ];
  buildInputs = [ gmp612 ];
  hardeningDisable = [ "all" ];
  dontStrip = true;
  dontFixup = true;

  buildPhase = ''
    runHook preBuild
    T=$NIX_BUILD_TOP/ghc-6.10.4
    grep -q "^FPTOOLS_TOP_ABS.*= $T\$" ${tree}/mk/config.mk
    cp -r ${tree} $T; chmod -R u+w $T; cd $T
    patch -p1 < ${./genapply.patch}

    (cd utils/genapply
     cp GenApply.hs Main.hs
     mhs -XCPP -DNO_REGS -i. -i../../libraries/pretty -i${../common/shims} \
       -i${../ghc622/shims-h98} Main -ogenapply.c
     cc -w -O1 -fno-pie -no-pie -I${mhs}/src/runtime -I${mhs}/src/runtime/unix \
        ${mhs}/src/runtime/main.c ${mhs}/src/runtime/eval.c genapply.c -lm -o genapply)

    cat >> mk/build.mk <<'EOF'
    GhcLibWays =
    GhcRTSWays =
    SplitObjs = NO
    SRC_CC_OPTS += -std=gnu89 -fpermissive -w -fwrapv
    SRC_HC_OPTS += -optc-std=gnu89 -optc-fpermissive -optc-w -optc-fwrapv
    EOF
    # libffi first, as the top-level make has it: the rts includes ffi.h,
    # and the rts package's extra-libraries name it. Its configure gets a
    # plain ar, as in the chain's 6.10.4.
    sed -i 's|CC=$(WhatGccIsCalled) $(SHELL) configure|CC=$(WhatGccIsCalled) AR=ar RANLIB=ranlib $(SHELL) configure|' libffi/Makefile
    make -C libffi all

    # no ghc-pkg: the package registration make does is skipped, and the
    # entry is written below
    make -C rts boot all GHC_INPLACE=${ghc}/bin/ghc HC=${ghc}/bin/ghc GHC_PKG_INPLACE=true

    # the rts package as `make install` describes it to ghc-pkg
    # (mk/package.mk), in package.conf's form by pkgconf.py
    # PACKAGE_CPP_OPTS is shell-quoted as the Makefile writes it
    opts=$(make -s -C rts show VALUE=PACKAGE_CPP_OPTS | sed 's/^PACKAGE_CPP_OPTS="//; s/"$//')
    eval "set -- $opts"
    (cd rts && gcc -E -undef -traditional -P -DINSTALLING \
       -DIMPORT_DIR='""' -DLIB_DIR="\"$out/lib\"" -DINCLUDE_DIR="\"$out/include\"" \
       -DDATA_DIR='""' -DHTML_DIR='""' -DHADDOCK_IFACE='""' -I../includes \
       -x c "$@" package.conf.in) \
      | grep -v '^#pragma GCC' | sed -e 's/""//g' -e 's/:[ \t]*,/: /g' > rts.pkg
    cat rts.pkg
    python3 ${./pkgconf.py} < rts.pkg > package.conf.entry
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm644 rts/libHSrts.a $out/lib/libHSrts.a
    install -Dm644 libffi/libffi.a $out/lib/libffi.a
    mkdir -p $out/include; cp -r includes/. $out/include/
    cp package.conf.entry $out/
    runHook postInstall
  '';
}
