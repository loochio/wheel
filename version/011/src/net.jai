// net.jai
// 29 Dec 2026

/*
netcode experiments
TODO
	- setup server/client
	- socket connection
	- serializer
	- UDP transport
	- reliable messaging

Lot of inspiration taken from yojimbo, Glenn Fielder
https://github.com/mas-bandwidth/yojimbo

netcode - https://github.com/mas-bandwidth/netcode
reliable - https://github.com/mas-bandwidth/reliable
serlialize - https://github.com/mas-bandwidth/serialize
*/

#import "Socket";

#insert #run engine_plugin("net");
net_tick :: (dt : float){}
net_render :: (dt : float){}

root : Socket;

net_init :: (){
	bind(root, "127.0.0.1", 20000);
}

net_deinit :: (){
	close_and_reset(*root);
}
