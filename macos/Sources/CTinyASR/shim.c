#include "shim.h"
#include <dispatch/dispatch.h>
#include <sys/sysctl.h>

void dictor_gcd_parallel_for(void *user, size_t n, tinyasr_task task, void *ctx) {
    (void)user;
    dispatch_apply_f(n, DISPATCH_APPLY_AUTO, ctx, task);
}

uint32_t dictor_perf_core_count(void) {
    int32_t count = 0;
    size_t size = sizeof(count);
    if (sysctlbyname("hw.perflevel0.physicalcpu", &count, &size, NULL, 0) == 0 && count > 0) {
        return (uint32_t)count;
    }
    return 1;
}
