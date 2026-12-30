// net.c

#include "net.h"

const EngineSystem SYSTEM_NET = {
	.name 			= "net",
	.proc_init 		= net_init,
	.proc_deinit 	= net_deinit,
	.proc_tick		= net_tick,
	.proc_render	= net_render,
};

void net_init() 
{
	printf("+++ net init\n");
}

void net_deinit() 
{
	printf("--- net deinit\n");
}

void net_tick(float dt) {}
void net_render(float dt) {}
