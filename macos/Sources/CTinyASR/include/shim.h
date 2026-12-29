#ifndef DICTOR_SHIM_H
#define DICTOR_SHIM_H

#include <stddef.h>
#include <stdint.h>
#include "tinyasr.h"

#ifdef __cplusplus
extern "C" {
#endif

void dictor_gcd_parallel_for(void *user, size_t n, tinyasr_task task, void *ctx);
uint32_t dictor_perf_core_count(void);

#ifdef __cplusplus
}
#endif

#endif
