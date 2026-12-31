--!strict
-- lune run lune/run.luau <job.json>     started by preview.py, motion.py and check.py from eggs/_base/tools
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local args = process.args
if args[1] == "--" then
	args = { table.unpack(args, 2) }
end
local job = serde.decode("json", fs.readFile(args[1]))

local function main()
	if job.mode == "record" then
		return require("./record")(job)
	elseif job.mode == "motion" then
		return require("./motion")(job)
	elseif job.mode == "check" then
		return require("./check")(job)
	end
	error("unknown mode " .. tostring(job.mode))
end

local ok, result = xpcall(main, function(problem)
	if type(problem) == "table" and problem.Clear then
		return { Error = problem.Clear }
	end
	return { Error = tostring(problem) .. "\n" .. debug.traceback("", 2) }
end)
fs.writeFile(job.out, serde.encode("json", if ok then result else result, false))
process.exit(if ok then 0 else 1)
