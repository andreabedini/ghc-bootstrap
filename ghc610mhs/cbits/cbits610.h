/* Prototypes for the C functions the mhs-emitted FFI wrappers in ghc610.c
   call by name (gcc >= 14 rejects implicit declarations). See cbits610.c. */
#include <stdint.h>
#include <unistd.h>
#include <time.h>
#include <stdio.h>
intptr_t genSymZh(void);
intptr_t ghc_strlen(void *a);
intptr_t ghc_memcmp(void *a1, void *a2, intptr_t len);
void setHeapSize(intptr_t n);
void enableTimingStats(void);
struct MD5Context;
void MD5Init(struct MD5Context *context);
void MD5Update(struct MD5Context *context, const uint8_t *buf, int len);
void MD5Final(uint8_t digest[16], struct MD5Context *context);
int u_gencat(int c);
int u_iswupper(int c);
int u_iswprint(int c);
int64_t ghc610_mtime(const char *path);
intptr_t ghc610_run(const char *pgm, char **argv, char **envp, const char *out);
