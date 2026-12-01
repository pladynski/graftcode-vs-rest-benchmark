# Rack app on Puma: POST /add {"a":1,"b":2} -> {"result":3}
require "json"
run lambda { |env|
  req = JSON.parse(env["rack.input"].read)
  [200, { "content-type" => "application/json" }, [JSON.generate({ result: req["a"] + req["b"] })]]
}
