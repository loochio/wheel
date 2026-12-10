-- Lua callback test
print("-- Running lua callback test --")

function on_callback(a)
	print("callback received " .. a)
	return a * 2
end