// net.h

#ifndef NET_H
#define NET_H

#include "engine.h"

void net_init();
void net_deinit();
void net_tick(float dt);
void net_render(float dt);

extern const EngineSystem SYSTEM_NET;

#endif //NET_H