# The chain's MicroHs 0.17.0.0 (../mhs, with its two array GC patches) plus
# mhs-patches/, for GHC 6.10.4. The patched compiler source is compiled by
# the chain's mhs, as ../mhs builds its generation 2, and runs in place.
# Built from the chain's mhs rather than from Hugs, so ../mhs and everything
# after it keep their hashes.
#
#   0003  dsUpdateCase: a record update on a polymorphic type did nothing
#         when the type's first constructor has no fields
#         (`data R a = A | R { x :: a, y :: Int }`,
#         `(R 'c' 1) { y = 2 }` keeps y = 1). GHC's Pat starts with
#         WildPat, so its pattern checker gave false overlap and
#         non-exhaustive warnings. Open on master.
#   0004  upstream 16fc60ec: the GC freed live empty arrays (compiling
#         ghc-prim's GHC.Tuple segfaulted in mark).
#   0005  the FFI table lacked the char and short peeks and pokes that mhs
#         counts as the runtime's (fixed on master).
#   0006  Int8, Int16 and Int32 wrap around, as GHC's do, instead of
#         raising Overflow: GHC's constant folding narrows literals with
#         fromInteger, and compiling base's GHC.Int panicked.
{ stdenv, mhs }:
stdenv.mkDerivation {
  pname = "mhs-ghc610";
  version = "0.17.0.0";
  src = mhs;
  patches = [
    ./mhs-patches/0003-microhs-record-update-default-arm-last.patch
    ./mhs-patches/0004-microhs-gc-keep-empty-arrays.patch
    ./mhs-patches/0005-microhs-ffi-table-char-short.patch
    ./mhs-patches/0006-microhs-narrow-ints-wrap.patch
  ];
  patchFlags = [ "-p0" ];
  hardeningDisable = [ "all" ];
  dontStrip = true;
  buildPhase = ''
    runHook preBuild
    ulimit -s unlimited 2>/dev/null || ulimit -s 4000000
    rm -f bin/mhs generated/mhs.c
    MHSDIR=$PWD ${mhs}/bin/mhs -i -imhs -isrc -ilib MicroHs.Main -ogenerated/mhs.c
    cc -w -O1 -fno-pie -no-pie -Isrc/runtime -Isrc/runtime/unix \
       src/runtime/main.c src/runtime/eval.c generated/mhs.c -lm -o bin/mhs
    runHook postBuild
  '';
  installPhase = ''
    runHook preInstall
    cp -r . $out
    runHook postInstall
  '';
}
