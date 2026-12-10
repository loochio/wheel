-- default Lua script
print("Starting default script")

local label = "my custom message"

function begin(dt)
	print("script begin: "..label);
end

function update(dt)
	local x = clip.getCameraX()
	local y = clip.getCameraY()

	if clip.keyDown("up") then
		clip.setCameraY(y + 1);
	end

	if clip.keyDown("down") then
		clip.setCameraY(y - 1);
	end

	if clip.keyDown("right") then
		clip.setCameraX(x + 1);
	end

	if clip.keyDown("left") then
		clip.setCameraX(x - 1);
	end

	--x = clip.getX()
	--y = clip.getY()
	--clip.setCameraX(x)
	--clip.setCameraY(y)
end