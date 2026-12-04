/* C support for GHC 6.10.4's compiler linked by mhs.
 *
 * ghc_strlen, ghc_memcmp: compiler/parser/cutils.c, with HsInt/HsAddr
 *   spelled out (that file needs GHC's Rts.h for the two RTS hooks).
 * setHeapSize, enableTimingStats: cutils.c's RTS hooks for -H<size> and
 *   -Rghc-timing; no-ops under the MicroHs runtime.
 * genSymZh: rts/RtsUtils.c's unique counter for UniqSupply.
 * MD5* and u_*: 6.10.4's compiler/utils/md5.c and base's cbits/WCsubst.c,
 *   compiled on their own by link.sh.
 */

#include <stdint.h>
#include <stdio.h>
#include <string.h>

intptr_t ghc_strlen(void *a) { return strlen((char *)a); }
intptr_t ghc_memcmp(void *a1, void *a2, intptr_t len) { return memcmp(a1, a2, len); }
void setHeapSize(intptr_t n) { (void)n; }
void enableTimingStats(void) { }

static intptr_t gen_sym_counter = 0;
intptr_t genSymZh(void) { return gen_sym_counter++; }

/* ghc610_mtime: the modification time of path in seconds, -1 if stat fails
 *   (DirectoryCompat.getModificationTime; MicroHs has no stat).
 * ghc610_run: run pgm (searched in PATH) with argv, in envp if not NULL,
 *   stdout and stderr both to the file out; the exit code, 127 if the exec
 *   failed, -1 on a signal or if out cannot be opened. ProcessCompat's
 *   runProcessToFile, which stands in for SysTools' runInteractiveProcess
 *   and its two reader threads.
 */
#include <errno.h>
#include <fcntl.h>
#include <unistd.h>
#include <sys/stat.h>
#include <sys/wait.h>

/* glibc declares it only under _GNU_SOURCE, which cbits610.h (included
   first, into the runtime too) does not set. */
int execvpe(const char *file, char *const argv[], char *const envp[]);

int64_t ghc610_mtime(const char *path)
{
    struct stat st;
    if (stat(path, &st) != 0) return -1;
    return (int64_t)st.st_mtime;
}

intptr_t ghc610_run(const char *pgm, char **argv, char **envp, const char *out)
{
    int fd = open(out, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (fd < 0) return -1;
    fflush(stdout); fflush(stderr);
    pid_t pid = fork();
    if (pid < 0) { close(fd); return -1; }
    if (pid == 0) {
        dup2(fd, 1); dup2(fd, 2); close(fd);
        if (envp) execvpe(pgm, argv, envp); else execvp(pgm, argv);
        _exit(127);
    }
    close(fd);
    int wstat;
    while (waitpid(pid, &wstat, 0) < 0)
        if (errno != EINTR) return -1;
    if (WIFEXITED(wstat)) return WEXITSTATUS(wstat);
    return -1;
}
